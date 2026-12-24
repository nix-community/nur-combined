obj-m := panel-novatek-nt36672a.o

all:
	$(MAKE) -C "$(KERNEL_DIR)" M="$(PWD)" modules
install:
	install -Dm444 panel-novatek-nt36672a.ko $(INSTALL_MOD_PATH)/drivers/gpu/drm/panel/panel-novatek-nt36672a.ko
