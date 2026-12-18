// SPDX-License-Identifier: GPL-2.0-only
/* ThinkBook 14 G8+ IPH, DYTC auxiliary modes on SWCN24WW. */
#include <linux/acpi.h>
#include <linux/dmi.h>
#include <linux/kobject.h>
#include <linux/module.h>
#include <linux/mutex.h>
#include <linux/power_supply.h>
#include <linux/workqueue.h>

#define DYTC_SET       1
#define DYTC_GET       2
#define DYTC_GET_EXT   0x0c
#define DYTC_VALID     BIT(20)
#define DYTC_AUTO      (0xf << 16)
#define DYTC_GEEK      BIT(8)  /* GET_EXT */
#define FUNC_APM       5
#define FUNC_AQM       6
#define AUX_FLAGS      (BIT(FUNC_APM) | BIT(FUNC_AQM))
#define STD_FLAG       BIT(0)

static acpi_handle dytc;
static struct kobject *profile;
static DEFINE_MUTEX(mode_lock);
static int override_ac = -1;
static void release_override(struct work_struct *work);
static DECLARE_DELAYED_WORK(watchdog, release_override);

static int command(u32 cmd, u32 *reply)
{
	union acpi_object arg = { .integer = { .type = ACPI_TYPE_INTEGER, .value = cmd } };
	struct acpi_object_list args = { .count = 1, .pointer = &arg };
	unsigned long long result;

	if (ACPI_FAILURE(acpi_evaluate_integer(dytc, NULL, &args, &result)) ||
	    (result & 0xff) != 1)
		return -EIO;
	*reply = result;
	return 0;
}

static int read_flags(void)
{
	u32 reply;
	int ret;

	ret = command(DYTC_GET_EXT, &reply);
	if (ret)
		return ret;
	if (reply & DYTC_GEEK)
		return -EBUSY;
	ret = command(DYTC_GET, &reply);
	return ret ? ret : (int)(reply >> 16);
}

static int ac_online(void)
{
	struct power_supply *ac = power_supply_get_by_name("ADP1");
	union power_supply_propval online;
	int ret;

	if (!ac)
		return -ENODEV;
	ret = power_supply_get_property(ac, POWER_SUPPLY_PROP_ONLINE, &online);
	power_supply_put(ac);
	if (ret)
		return ret;
	return online.intval == 0 || online.intval == 1 ? online.intval : -EIO;
}

static int set_aux(int fn, bool enable)
{
	u32 reply;
	int ret;

	ret = command(DYTC_SET | (fn << 12) | DYTC_AUTO |
		      (enable ? DYTC_VALID : 0), &reply);
	if (ret)
		return ret;
	return !!((reply >> 16) & BIT(fn)) == enable ? 0 : -EIO;
}

/* Clearing just the auxiliary bit preserves a concurrent Fn+Q or KDE choice.
 * DYTC RESET would also clear unrelated firmware state. */
static int clear_aux(int flags)
{
	int ret;

	if (flags & BIT(FUNC_APM)) {
		ret = set_aux(FUNC_APM, false);
		if (ret)
			return ret;
	}
	return flags & BIT(FUNC_AQM) ? set_aux(FUNC_AQM, false) : 0;
}

static void release_override(struct work_struct *work)
{
	int flags, ret = 0;

	mutex_lock(&mode_lock);
	flags = read_flags();
	if (flags < 0) {
		ret = flags;
	} else if (flags & AUX_FLAGS) {
		if (override_ac < 0 || ac_online() != override_ac ||
		    (flags & ~AUX_FLAGS) != STD_FLAG)
			ret = clear_aux(flags);
		else
			schedule_delayed_work(&watchdog, 2 * HZ);
	}
	if (ret) {
		pr_warn_ratelimited("thinkbook21vg_profile: cannot release override (%d)\n", ret);
		schedule_delayed_work(&watchdog, 2 * HZ);
	}
	mutex_unlock(&mode_lock);
}

static ssize_t mode_show(struct kobject *kobj, struct kobj_attribute *attr, char *buf)
{
	int flags;

	mutex_lock(&mode_lock);
	flags = read_flags();
	mutex_unlock(&mode_lock);
	if (flags < 0)
		return flags;
	switch (flags & AUX_FLAGS) {
	case 0:
		return sysfs_emit(buf, "off\n");
	case BIT(FUNC_APM):
		return sysfs_emit(buf, "apm\n");
	case BIT(FUNC_AQM):
		return sysfs_emit(buf, "aqm\n");
	default:
		return -EIO;
	}
}

static ssize_t mode_store(struct kobject *kobj, struct kobj_attribute *attr,
			  const char *buf, size_t count)
{
	int flags, fn, ret, ac = -1;

	if (sysfs_streq(buf, "apm"))
		fn = FUNC_APM;
	else if (sysfs_streq(buf, "aqm"))
		fn = FUNC_AQM;
	else if (sysfs_streq(buf, "off"))
		fn = 0;
	else
		return -EINVAL;

	mutex_lock(&mode_lock);
	flags = read_flags();
	if (flags < 0) {
		ret = flags;
		goto out;
	}
	/* The standard platform profile belongs to ideapad_laptop. */
	if (fn) {
		ac = ac_online();
		if (ac < 0 || (flags & ~AUX_FLAGS) != STD_FLAG) {
			ret = ac < 0 ? ac : -EBUSY;
			goto out;
		}
	}
	ret = clear_aux(flags);
	if (ret || !fn)
		goto out;

	flags = read_flags();
	if (flags != STD_FLAG) {
		ret = flags < 0 ? flags : -EBUSY;
		goto out;
	}
	/* An override belongs only to the power source on which it was selected. */
	ret = set_aux(fn, true);
	flags = read_flags();
	if (ret || flags != (STD_FLAG | BIT(fn)) || ac_online() != ac) {
		override_ac = -1;
		ret = ret ?: -EIO;
		if (flags >= 0 && !clear_aux(flags))
			goto out;
	} else {
		override_ac = ac;
	}
	schedule_delayed_work(&watchdog, 2 * HZ);
out:
	mutex_unlock(&mode_lock);
	return ret ? ret : count;
}

static struct kobj_attribute mode_attr = __ATTR_RW(mode);

static int __init thinkbook_profile_init(void)
{
	int ret;

	if (!dmi_match(DMI_SYS_VENDOR, "LENOVO") ||
	    !dmi_match(DMI_PRODUCT_NAME, "21VG") ||
	    !dmi_match(DMI_PRODUCT_VERSION, "ThinkBook 14 G8+ IPH") ||
	    !dmi_match(DMI_BIOS_VERSION, "SWCN24WW"))
		return -ENODEV;
	if (ACPI_FAILURE(acpi_get_handle(NULL, "\\_SB.PC00.LPCB.Q_EC.VPC0.DYTC", &dytc)))
		return -ENODEV;

	profile = kobject_create_and_add(KBUILD_MODNAME, kernel_kobj);
	if (!profile)
		return -ENOMEM;
	ret = sysfs_create_file(profile, &mode_attr.attr);
	if (ret)
		kobject_put(profile);
	return ret;
}

static void __exit thinkbook_profile_exit(void)
{
	int flags;

	sysfs_remove_file(profile, &mode_attr.attr);
	cancel_delayed_work_sync(&watchdog);
	flags = read_flags();
	if (flags >= 0 && clear_aux(flags))
		pr_warn("thinkbook21vg_profile: failed to clear override on unload\n");
	kobject_put(profile);
}

module_init(thinkbook_profile_init);
module_exit(thinkbook_profile_exit);
MODULE_ALIAS("dmi:*:bvrSWCN24WW:*:svnLENOVO:pn21VG:*");
MODULE_DESCRIPTION("ThinkBook 21VG APM and AQM profiles");
MODULE_VERSION("0.2");
MODULE_LICENSE("GPL");
