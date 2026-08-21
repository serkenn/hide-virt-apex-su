# Hide virt-apex su

A KernelSU / Magisk module that removes the single loudest root signal left behind by
temporary-root exploits: a `su` binary sitting in `/apex/com.android.virt/bin`.

## The problem

Exploit-based rooting tools (Root My Pixel and similar) need a `su` somewhere apps can
reach, so they stack a `tmpfs` over `/apex/com.android.virt/bin` and drop a small `su`
stub into it. Running the exploit again stacks another layer on top:

```
16733 218 0:434 / /apex/com.android.virt/bin rw,relatime - tmpfs tmpfs rw,...
16734 16733 0:435 / /apex/com.android.virt/bin rw,relatime - tmpfs tmpfs rw,...
22759 16734 0:606 / /apex/com.android.virt/bin rw,relatime - tmpfs tmpfs rw,...
22760 22759 0:607 / /apex/com.android.virt/bin rw,relatime - tmpfs tmpfs rw,...
```

The catch is that `/apex/com.android.virt/bin` is part of the `PATH` every app process
inherits from zygote:

```
PATH=/product/bin:/apex/com.android.runtime/bin:/apex/com.android.art/bin:/apex/com.android.virt/bin:/system_ext/bin:/system/bin:...
```

RootBeer — and the large number of shipping apps that vendor a copy of it — walks `PATH`
looking for a file named `su`, and separately runs `/system/bin/which su`. Both find the
stub on the first try. It does not matter how well the rest of the setup is hidden:
KernelSU's denylist, Zygisk Next, SuSFS and a passing Play Integrity check all leave this
one untouched, because it is an ordinary file in an ordinary directory.

As a bonus, the tmpfs shadows the real APEX `bin` (`crosvm`, `virtmgr`,
`virtualizationservice`, ...), so the Android Virtualization Framework is broken for as
long as it is mounted.

## What the module does

On every boot it waits for zygote, then detaches all stacked `tmpfs` layers over
`/apex/com.android.virt/bin` **inside the zygote mount namespaces**. Every app forked
afterwards sees the genuine APEX `bin` again, with no `su` in it.

`init`'s mount namespace is deliberately left alone, so the root stack keeps whatever it
relies on — only app-facing namespaces are cleaned.

It also restores SELinux to enforcing if the exploit left it permissive, since apps read
`/sys/fs/selinux/enforce` directly and treat permissive as a root signal.

## Why not SuSFS

SuSFS's `add_sus_path` is the natural tool for this, but it is a kernel feature — on the
stock GKI kernels these exploits target, `CONFIG_KSU_SUSFS_SUS_PATH` is not compiled in
and the command fails with `SUSFS operation not supported, please enable it in kernel`.
Detaching the mount needs nothing from the kernel.

## Install

Flash the zip from [Releases](../../releases) in the KernelSU / Magisk manager, or drop
the files into `/data/adb/modules/hide-virt-apex-su/` by hand.

If your root came from an exploit that does not survive a reboot, use the manager's
**soft reboot** rather than a full one after installing.

## Verify

```sh
# before: four tmpfs layers and a lone su
adb shell su -c 'grep com.android.virt/bin /proc/$(pidof zygote64)/mountinfo'

# after: no layers, real APEX bin
adb shell su -c 'ls /apex/com.android.virt/bin'
crosvm  crosvm_vu_fs  crosvm_vu_snd  early_virtmgr  fd_server
vfio_handler  virtmgr  virtualizationservice  vm  vmnic
```

`/data/adb/modules/hide-virt-apex-su/last_run.log` records what the last run did.

## 日本語

エクスプロイト系の一時 root（Root My Pixel など）は `/apex/com.android.virt/bin` に
tmpfs を被せて `su` を置きます。このディレクトリはアプリの `PATH` に含まれているため、
RootBeer 系の root 判定（Coke ON など多数のアプリが利用）に一発で引っかかります。
KernelSU の denylist や Zygisk Next、SuSFS、Play Integrity をすべて通していても、
ここだけは素通しになります。

本モジュールは起動のたびに zygote のマウント名前空間からその tmpfs を全層 detach し、
本来の APEX `bin` を復元します（AVF も直ります）。init 側の名前空間は触りません。
併せて SELinux が permissive のままなら enforcing に戻します。

SuSFS の `sus_path` が使えれば済む話ですが、対象となる純正 GKI カーネルでは
`CONFIG_KSU_SUSFS_SUS_PATH` が無効でコマンド自体が失敗するため、マウントを外す方式に
しています。

## License

MIT
