#
# SPDX-FileCopyrightText: 2026 zanfss0
# SPDX-License-Identifier: GPL-3.0-only
#
# LineageOS 23 dropped two things this phone depends on:
#  - boot images with a separate dt.img, the only device tree the stock
#    bootloader can read;
#  - a recovery kernel with its own config. The recovery partition is only
#    16.1 MiB, so the recovery needs a smaller kernel.
#
# build/core/Makefile includes this file through BOARD_CUSTOM_BOOTIMG_MK. The
# kernel macros come from vendor/lineage/build/tasks/kernel.mk, which is parsed
# later: use them only inside recipes.

MONTANA_ADD_DT := $(HOST_OUT_EXECUTABLES)/bootimg_add_dt
MONTANA_DTBTOOL := $(HOST_OUT_EXECUTABLES)/$(TARGET_CUSTOM_DTBTOOL)
MONTANA_KERNEL_OUT := $(TARGET_OUT_INTERMEDIATES)/KERNEL_OBJ

# Device tree image. The DTBs are built together with the kernel.
MONTANA_DTIMAGE := $(PRODUCT_OUT)/dt.img

$(MONTANA_DTIMAGE): $(MONTANA_DTBTOOL) $(INSTALLED_KERNEL_TARGET)
	$(call pretty,"Target dt image: $@")
	$(hide) $(MONTANA_DTBTOOL) $(BOARD_DTBTOOL_ARGS) -o $@ -s $(BOARD_KERNEL_PAGESIZE) \
	    -p $(MONTANA_KERNEL_OUT)/scripts/dtc/ $(MONTANA_KERNEL_OUT)/arch/$(TARGET_ARCH)/boot/dts/
	$(hide) chmod a+r $@

# Recovery kernel. It waits for the main kernel so that both do not compete for
# the CPU and memory.
MONTANA_RECOVERY_KERNEL_OUT := $(TARGET_OUT_INTERMEDIATES)/RECOVERY_KERNEL_OBJ
MONTANA_RECOVERY_DEFCONFIG := $(TARGET_KERNEL_SOURCE)/arch/$(TARGET_ARCH)/configs/$(MONTANA_RECOVERY_KERNEL_CONFIG)
MONTANA_RECOVERY_KERNEL := $(PRODUCT_OUT)/recovery_kernel

$(MONTANA_RECOVERY_KERNEL): $(MONTANA_RECOVERY_DEFCONFIG) $(INSTALLED_KERNEL_TARGET)
	$(call pretty,"Target recovery kernel: $@")
	$(hide) mkdir -p $(MONTANA_RECOVERY_KERNEL_OUT)
	$(call make-kernel-config,$(MONTANA_RECOVERY_KERNEL_OUT),$(MONTANA_RECOVERY_DEFCONFIG))
	$(call internal-make-kernel-target,$(MONTANA_RECOVERY_KERNEL_OUT),$(BOARD_KERNEL_IMAGE_NAME))
	$(hide) cp $(MONTANA_RECOVERY_KERNEL_OUT)/arch/$(TARGET_ARCH)/boot/$(BOARD_KERNEL_IMAGE_NAME) $@

# $(1): output image
# $(2): kernel
# $(3): the other mkbootimg arguments
# $(4): partition size
define montana-build-bootimage
$(hide) $(MKBOOTIMG) --kernel $(2) $(3) $(INTERNAL_MKBOOTIMG_VERSION_ARGS) $(BOARD_MKBOOTIMG_ARGS) --output $(1)
$(hide) $(MONTANA_ADD_DT) --dt $(MONTANA_DTIMAGE) $(1)
$(hide) $(call assert-max-image-size,$(1),$(4))
endef

$(INSTALLED_BOOTIMAGE_TARGET): $(MKBOOTIMG) $(MONTANA_ADD_DT) $(INSTALLED_KERNEL_TARGET) $(INTERNAL_BOOTIMAGE_FILES) $(MONTANA_DTIMAGE)
	$(call pretty,"Target boot image: $@")
	$(call montana-build-bootimage,$@,$(INSTALLED_KERNEL_TARGET),$(INTERNAL_BOOTIMAGE_ARGS),$(BOARD_BOOTIMAGE_PARTITION_SIZE))

# build/core/Makefile already added the main kernel to the recovery arguments
MONTANA_RECOVERYIMAGE_ARGS = $(subst --kernel $(recovery_kernel),,$(INTERNAL_RECOVERYIMAGE_ARGS))

$(INSTALLED_RECOVERYIMAGE_TARGET): $(recoveryimage-deps) $(MONTANA_ADD_DT) $(MONTANA_RECOVERY_KERNEL) $(MONTANA_DTIMAGE)
	$(call pretty,"Target recovery image: $@")
	$(call montana-build-bootimage,$@,$(MONTANA_RECOVERY_KERNEL),$(MONTANA_RECOVERYIMAGE_ARGS),$(BOARD_RECOVERYIMAGE_PARTITION_SIZE))
