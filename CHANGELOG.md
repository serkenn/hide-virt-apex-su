## v1.0.0

- Initial release.
- Detach every stacked `tmpfs` layer over `/apex/com.android.virt/bin` in the zygote
  mount namespaces, restoring the real APEX `bin`.
- Restore SELinux enforcing when the exploit left it permissive.
