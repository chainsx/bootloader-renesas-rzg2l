#!/bin/bash

CURDIR=$(pwd)
TFA_DIR=${CURDIR}/bsp-src/renesas-tf-a
UBOOT_DIR=${CURDIR}/bsp-src/renesas-uboot
FLASH_WRITER_DIR=${CURDIR}/bsp-src/renesas-flash-writer
TFA_BUILD_DIR=${CURDIR}/build/tf-a
UBOOT_BUILD_DIR=${CURDIR}/build/uboot
FLASH_WRITER_BUILD_DIR=${CURDIR}/build/flash-writer
OUTPUT_DIR=${CURDIR}/output
CROSS_COMPILE=aarch64-linux-gnu-

rm -rf ${OUTPUT_DIR}
mkdir ${OUTPUT_DIR}

# U-Boot

cd ${UBOOT_DIR}
make ARCH=arm CROSS_COMPILE=${CROSS_COMPILE} O=${UBOOT_BUILD_DIR} mys-rzg2l_defconfig
make ARCH=arm CROSS_COMPILE=${CROSS_COMPILE} O=${UBOOT_BUILD_DIR} -j$(nproc)

# TF-A

cd ${TFA_DIR}
make PLAT=g2l CROSS_COMPILE=${CROSS_COMPILE} BUILD_PLAT=${TFA_BUILD_DIR} BOARD=smarc_pmic_1 all -j$(nproc)
rm -f ${TFA_BUILD_DIR}/bl2_bp.bin ${TFA_BUILD_DIR}/bootparams.bin ${TFA_BUILD_DIR}/build-tf-a.sh
cp ${TFA_DIR}/build-tf-a.sh ${TFA_BUILD_DIR}
cd ${TFA_BUILD_DIR}
bash build-tf-a.sh
cp bl2_bp.bin ${OUTPUT_DIR}

# Fip
fiptool create --align 16 \
	--soc-fw ${TFA_BUILD_DIR}/bl31.bin \
	--nt-fw ${UBOOT_BUILD_DIR}/u-boot.bin \
	${OUTPUT_DIR}/fip.bin

${CROSS_COMPILE}objcopy \
	-I binary \
	-O srec \
	--adjust-vma=0x00000000 \
	--srec-forceS3 \
	${OUTPUT_DIR}/fip.bin \
	${OUTPUT_DIR}/fip.srec
${CROSS_COMPILE}objcopy \
	-I binary \
	-O srec \
	--adjust-vma=0x00011E00 \
	--srec-forceS3 \
	${OUTPUT_DIR}/bl2_bp.bin \
	${OUTPUT_DIR}/bl2_bp.srec

# Flash_Writer

if [ ! -d ${FLASH_WRITER_BUILD_DIR} ]; then
	mkdir -p ${FLASH_WRITER_BUILD_DIR}
fi

cd ${FLASH_WRITER_DIR}
CROSS_COMPILE=${CROSS_COMPILE} make -f makefile.linaro \
	BOARD=RZG2L_SMARC_PMIC_1GB \
	OUTPUT_DIR=${FLASH_WRITER_BUILD_DIR}/AArch64_output \
	OBJECT_DIR=${FLASH_WRITER_BUILD_DIR}/AArch64_obj

cp ${FLASH_WRITER_BUILD_DIR}/AArch64_output/Flash_Writer_SCIF_RZG2L_SMARC_PMIC_1GB_DDR4_1GB_1PCS.mot \
	${OUTPUT_DIR}

echo "Done."
