sources: regdb third_party/linux_mainline/Makefile third_party/uboot-mainline/Makefile third_party/buildroot/Makefile

third_party/linux_mainline/Makefile:
	bash scripts/fetch.sh linux_mainline https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git v7.2.9 5fce161649b4d779d1b76d9fcd52dc77779774b8
third_party/uboot-mainline/Makefile:
	bash scripts/fetch.sh uboot-mainline https://github.com/u-boot/u-boot.git v2026.10 5508406582f6f7120dce0c4b3059819a41788db2
third_party/buildroot/Makefile:
	bash scripts/fetch.sh buildroot https://github.com/buildroot/buildroot.git 2026.02 52ee2f5644da5389634b2465f1dc31deb5a4807c

.PHONY: regdb
regdb: third_party/wireless-regdb/regulatory.db
	cd third_party/wireless-regdb && sha256sum -c ../../configs/regdb.sha256

third_party/wireless-regdb/regulatory.db:
	bash scripts/fetch.sh wireless-regdb https://git.kernel.org/pub/scm/linux/kernel/git/sforshee/wireless-regdb.git HEAD 37dcea0e6e5effb4228fe385e906edba3cbee389
