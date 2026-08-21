#!/system/bin/sh
SKIPUNZIP=0

ui_print "- Hide virt-apex su"
ui_print "  target: /apex/com.android.virt/bin"

if ! grep -q " /apex/com.android.virt/bin " /proc/1/mountinfo 2>/dev/null; then
    ui_print "! No tmpfs stacked on /apex/com.android.virt/bin was found."
    ui_print "! Installing anyway - the module is a no-op on such a device."
fi

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
