obj-m := pmi8998_fg.o

all:
	$(MAKE) -C "$(KERNEL_DIR)" M="$(PWD)" modules
install:
	install -Dm444 pmi8998_fg.ko $(INSTALL_MOD_PATH)/drivers/power/supply/pmi8998_fg.ko
