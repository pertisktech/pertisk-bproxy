Name:           pertisk-bproxy
Version:        %{version}
Release:        1%{?dist}
Summary:        Pertisk BProxy reverse proxy
License:        Apache-2.0
URL:            https://github.com/pertisktech/pertisk-bproxy
Obsoletes:      pertisk-b-proxy < 0.2.0
Provides:       pertisk-b-proxy = %{version}-%{release}
Requires:       httpd-tools
Requires:       shadow-utils
Requires:       openssl-libs
Requires(post): systemd
Requires(preun): systemd
Requires(postun): systemd

%description
Lab package for the Blood pertisk reverse proxy. Blood TLS and crypto in
toolchain 0.0.26 are pre-alpha and unaudited. Keep the Rust proxy as the
public edge until cutover.

%prep

%build

%install
rm -rf %{buildroot}
install -d %{buildroot}%{_bindir}
install -d %{buildroot}%{_sysconfdir}/pertisk-bproxy
install -d %{buildroot}%{_unitdir}
install -d %{buildroot}%{_sysconfdir}/sysctl.d
install -d %{buildroot}%{_datadir}/pertisk-bproxy/admin
install -d %{buildroot}%{_sharedstatedir}/pertisk-bproxy
install -d %{buildroot}%{_localstatedir}/log/pertisk-bproxy
install -m 0755 %{_sourcedir}/pertisk-bproxy %{buildroot}%{_bindir}/pertisk-bproxy
install -m 0644 %{_sourcedir}/pertisk-bproxy.service %{buildroot}%{_unitdir}/pertisk-bproxy.service
install -m 0640 %{_sourcedir}/pertisk-bproxy.conf %{buildroot}%{_sysconfdir}/pertisk-bproxy/pertisk-bproxy.conf
install -m 0644 %{_sourcedir}/99-pertisk-bproxy.conf %{buildroot}%{_sysconfdir}/sysctl.d/99-pertisk-bproxy.conf
if [ -d %{_sourcedir}/admin-dist ]; then
  cp -a %{_sourcedir}/admin-dist %{buildroot}%{_datadir}/pertisk-bproxy/admin/dist
fi

%pre
getent group pertisk-bproxy >/dev/null || groupadd -r pertisk-bproxy
getent passwd pertisk-bproxy >/dev/null || useradd -r -g pertisk-bproxy -d %{_sharedstatedir}/pertisk-bproxy -s /sbin/nologin -c "pertisk-bproxy" pertisk-bproxy

%post
%systemd_post pertisk-bproxy.service
if [ -f %{_sysconfdir}/sysctl.d/99-pertisk-bproxy.conf ]; then
  sysctl -p %{_sysconfdir}/sysctl.d/99-pertisk-bproxy.conf >/dev/null 2>&1 || true
fi
if systemctl is-active --quiet pertisk-b-proxy.service 2>/dev/null; then
  systemctl stop pertisk-b-proxy.service || true
fi
migrate_old=0
if [ -d %{_sharedstatedir}/pertisk-b-proxy ] && [ ! -f %{_sharedstatedir}/pertisk-bproxy/proxy.sqlite ]; then
  cp -a %{_sharedstatedir}/pertisk-b-proxy/. %{_sharedstatedir}/pertisk-bproxy/ || true
  migrate_old=1
fi
if [ "$migrate_old" = 1 ] && [ -f %{_sysconfdir}/pertisk-b-proxy/pertisk-b-proxy.conf ]; then
  sed 's#pertisk-b-proxy#pertisk-bproxy#g' %{_sysconfdir}/pertisk-b-proxy/pertisk-b-proxy.conf > %{_sysconfdir}/pertisk-bproxy/pertisk-bproxy.conf
fi
chown -R pertisk-bproxy:pertisk-bproxy %{_sharedstatedir}/pertisk-bproxy %{_localstatedir}/log/pertisk-bproxy
chmod 0750 %{_sharedstatedir}/pertisk-bproxy %{_localstatedir}/log/pertisk-bproxy
if [ -f %{_sysconfdir}/pertisk-bproxy/pertisk-bproxy.conf ]; then
  if grep -q '^PERTISK_VERSION=' %{_sysconfdir}/pertisk-bproxy/pertisk-bproxy.conf; then
    sed -i "s/^PERTISK_VERSION=.*/PERTISK_VERSION=%{version}/" %{_sysconfdir}/pertisk-bproxy/pertisk-bproxy.conf
  else
    printf '\nPERTISK_VERSION=%s\n' '%{version}' >> %{_sysconfdir}/pertisk-bproxy/pertisk-bproxy.conf
  fi
  chown root:pertisk-bproxy %{_sysconfdir}/pertisk-bproxy/pertisk-bproxy.conf
fi

%preun
%systemd_preun pertisk-bproxy.service

%postun
%systemd_postun_with_restart pertisk-bproxy.service

%files
%{_bindir}/pertisk-bproxy
%{_unitdir}/pertisk-bproxy.service
%config(noreplace) %{_sysconfdir}/sysctl.d/99-pertisk-bproxy.conf
%dir %{_sysconfdir}/pertisk-bproxy
%config(noreplace) %{_sysconfdir}/pertisk-bproxy/pertisk-bproxy.conf
%dir %{_datadir}/pertisk-bproxy
%{_datadir}/pertisk-bproxy/admin
%attr(0750,pertisk-bproxy,pertisk-bproxy) %dir %{_sharedstatedir}/pertisk-bproxy
%attr(0750,pertisk-bproxy,pertisk-bproxy) %dir %{_localstatedir}/log/pertisk-bproxy

%changelog
* Tue Dec 29 2026 Pertisk Team <ops@pertisk.tech> - 0.1.0-1
- Rename lab RPM, unit, user, and paths from pertisk-b-proxy to pertisk-bproxy.
