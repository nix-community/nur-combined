snd-soc-tas2559-objs := tas2559.o
obj-m := snd-soc-tas2559.o

all:
	$(MAKE) -C "$(KERNEL_DIR)" M="$(PWD)" modules
install:
	install -Dm444 snd-soc-tas2559.ko $(INSTALL_MOD_PATH)/drivers/sound/soc/codecs/snd-soc-tas2559.ko
