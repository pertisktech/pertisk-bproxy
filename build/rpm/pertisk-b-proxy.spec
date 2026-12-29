Name:           pertisk-b-proxy
Version:        %{version}
Release:        1%{?dist}
Summary:        Blood rewrite of the pertisk reverse proxy
License:        Apache-2.0
URL:            https://github.com/pertisktech/pertisk-proxy
Requires:       httpd-tools
Requires:       shadow-utils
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
install -d %{buildroot}%{_sysconfdir}/pertisk-b-proxy
install -d %{buildroot}%{_unitdir}
install -d %{buildroot}%{_datadir}/pertisk-b-proxy/admin
install -d %{buildroot}%{_sharedstatedir}/pertisk-b-proxy
install -d %{buildroot}%{_localstatedir}/log/pertisk-b-proxy
install -m 0755 %{_sourcedir}/pertisk-b-proxy %{buildroot}%{_bindir}/pertisk-b-proxy
install -m 0644 %{_sourcedir}/pertisk-b-proxy.service %{buildroot}%{_unitdir}/pertisk-b-proxy.service
install -m 0640 %{_sourcedir}/pertisk-b-proxy.conf %{buildroot}%{_sysconfdir}/pertisk-b-proxy/pertisk-b-proxy.conf
if [ -d %{_sourcedir}/admin-dist ]; then
  cp -a %{_sourcedir}/admin-dist %{buildroot}%{_datadir}/pertisk-b-proxy/admin/dist
fi

%pre
getent group pertisk-b-proxy >/dev/null || groupadd -r pertisk-b-proxy
getent passwd pertisk-b-proxy >/dev/null || useradd -r -g pertisk-b-proxy -d %{_sharedstatedir}/pertisk-b-proxy -s /sbin/nologin -c "pertisk-b-proxy" pertisk-b-proxy

%post
%systemd_post pertisk-b-proxy.service
chown -R pertisk-b-proxy:pertisk-b-proxy %{_sharedstatedir}/pertisk-b-proxy %{_localstatedir}/log/pertisk-b-proxy
chmod 0750 %{_sharedstatedir}/pertisk-b-proxy %{_localstatedir}/log/pertisk-b-proxy
if [ -f %{_sysconfdir}/pertisk-b-proxy/pertisk-b-proxy.conf ]; then
  chown root:pertisk-b-proxy %{_sysconfdir}/pertisk-b-proxy/pertisk-b-proxy.conf
fi

%preun
%systemd_preun pertisk-b-proxy.service

%postun
%systemd_postun_with_restart pertisk-b-proxy.service

%files
%{_bindir}/pertisk-b-proxy
%{_unitdir}/pertisk-b-proxy.service
%dir %{_sysconfdir}/pertisk-b-proxy
%config(noreplace) %{_sysconfdir}/pertisk-b-proxy/pertisk-b-proxy.conf
%dir %{_datadir}/pertisk-b-proxy
%{_datadir}/pertisk-b-proxy/admin
%attr(0750,pertisk-b-proxy,pertisk-b-proxy) %dir %{_sharedstatedir}/pertisk-b-proxy
%attr(0750,pertisk-b-proxy,pertisk-b-proxy) %dir %{_localstatedir}/log/pertisk-b-proxy

%changelog
* Tue Dec 29 2026 Pertisk Team <ops@pertisk.tech> - 0.1.0-1
- Lab RPM with systemd unit for the Blood proxy.
