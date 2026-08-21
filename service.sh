#!/system/bin/sh
#
# Temporary-root exploits (Root My Pixel and friends) drop their su binary into
# a tmpfs stacked over /apex/com.android.virt/bin.  Running the exploit twice
# stacks two tmpfs mounts, and so on.  Because that directory is part of the
# PATH every app process inherits from zygote, any root check that walks PATH
# looking for a file named "su" -- RootBeer and the many apps that vendor it --
# finds it on the first try, no matter how well the rest of the setup is hidden.
#
# Detaching those mounts inside the zygote namespaces restores the genuine APEX
# bin (crosvm, virtmgr, ...) for every app forked afterwards.  init's namespace
# is deliberately left alone so the root stack keeps whatever it relies on.
#
MODDIR=${0%/*}
MNT=/apex/com.android.virt/bin
LOG=$MODDIR/last_run.log

# Detach every tmpfs layer stacked on $MNT inside pid's mount namespace.
detach() {
    pid=$1
    i=0
    while [ $i -lt 8 ]; do
        grep -q " $MNT " /proc/$pid/mountinfo 2>/dev/null || return 0
        nsenter -t "$pid" -m -- umount -l "$MNT" 2>/dev/null || return 1
        i=$((i + 1))
    done
}

{
    echo "start $(date)"

    # service.sh runs before zygote on a cold boot; wait for it.
    i=0
    while [ $i -lt 120 ]; do
        pidof zygote64 >/dev/null 2>&1 && break
        sleep 1
        i=$((i + 1))
    done
    sleep 5

    for name in zygote64 zygote zygote_next webview_zygote zn-nsdaemon-zygote; do
        for pid in $(pidof "$name" 2>/dev/null); do
            detach "$pid"
            echo "$name/$pid left=$(grep -c " $MNT " /proc/$pid/mountinfo 2>/dev/null)"
        done
    done

    # The same exploits leave SELinux permissive, which is a root signal of its
    # own -- apps read /sys/fs/selinux/enforce directly.
    if [ "$(getenforce)" = "Permissive" ]; then
        setenforce 1
        echo "selinux -> $(getenforce)"
    fi

    echo "done $(date)"
} > "$LOG" 2>&1
