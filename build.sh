#!/bin/bash
format_bytes() {
	numfmt --to=iec-i --suffix=B "$@"
}
usage() {
	echo "download shim mode: sudo bash builder.sh [board name]"
	echo "local shim mode: sudo bash builder.sh /path/to/shim/shim.bin offline"
	echo "make sure to build on raw shim"
}
credits() {
	echo "mercury workshop: wax for helping ts exist"
    echo "kxtz: kvs builder for goated idea to use fdisk to delete useless shim partitons"
    echo "also kvs builder lowk reminded me of where files needed to go on stateful"
    echo "soap on tn: idea to bring ts back"
    echo "aeriatelabs or however the fuck you spell it: og nano shim"
}
is_ext2() {
	local rootfs="$1"
	local offset="${2-0}"

	local sb_magic_offset=$((0x438))
	local sb_value=$(dd if="$rootfs" skip=$((offset + sb_magic_offset)) \
		count=2 bs=1 2>/dev/null)
	local expected_sb_value=$(printf '\123\357')
	if [ "$sb_value" = "$expected_sb_value" ]; then
		return 0
	fi
	return 1
}
enable_rw_mount() {
	local rootfs="$1"
	local offset="${2-0}"

	if ! is_ext2 "$rootfs" $offset; then
		echo "enable_rw_mount called on non-ext2 filesystem: $rootfs $offset" 1>&2
		return 1
	fi

	local ro_compat_offset=$((0x464 + 3))
	printf '\000' |
		dd of="$rootfs" seek=$((offset + ro_compat_offset)) \
			conv=notrunc count=1 bs=1 2>/dev/null
}
get_final_sector() {
	"sfdisk" -l -o end "$1" 2>/dev/null | grep "^\s*[0-9]" | awk '{print $1}' | sort -nr | head -n 1
}
truncate_image() {
	local buffer=35
	local sector_size=$(sfdisk -l "$1" | grep "Sector size" | awk '{print $4}')
	local final_sector=$(get_final_sector "$1")
	local end_bytes=$(((final_sector + buffer) * sector_size))

    echo "Truncating image to $(format_bytes "$end_bytes")"
	truncate -s "$end_bytes" "$1"

	# recreate backup gpt table/header
	sgdisk -e "$1" 2>&1 | sed 's/\a//g'
}
get_sector_size() {
	"sfdisk" -l "$1" 2>/dev/null | grep -m 1 "^Sector size" | awk '{print $4}'
}
board="$1"
if [[ "$board" == "" ]]; then
  usage
fi
if [[ "$2" == "offline" ]]; then
  shimbin="$1"
else
  curl -LOf "https://dl.cros.download/files/${board}/${board}.zip"
  unzip "$board.zip"
  shimbin="$board.bin"
fi
echo "if you get command not found install the dependency required and try again"
loop=$(losetup -fP --show "$shimbin")

enable_rw_mount "${loop}p3"
mkdir -p /tmp/shimmnt
e2fsck -fy "${loop}p3"
resize2fs -M -p "${loop}p3"
sector_size=$(get_sector_size "$loop")
block_size=$(tune2fs -l "${loop}p3" | grep "Block size" | awk '{print $3}')
block_count=$(tune2fs -l "${loop}p3" | grep "Block count" | awk '{print $3}')
original_sectors=$(cgpt show -i 3 -s -n -q "${loop}")
original_bytes=$((original_sectors * sector_size))
resized_bytes=$((block_count * block_size))
resized_sectors=$((resized_bytes / sector_size))
cgpt add -i 3 -s "$resized_sectors" "${loop}"
partx -u -n 3 "${loop}"
sudo fdisk "${loop}" <<EOF
d
12
d
11
d
10
d
9
d
8
d
7
d
6
d
5
d
4
d
1
n
1

+1mb
w
EOF
sudo mkfs.ext4 "${loop}p1"
sudo mount "${loop}p1" /tmp/shimmnt
mkdir -p /tmp/shimmnt/dev_image/etc/
touch /tmp/shimmnt/dev_image/etc/lsb-factory
sudo umount "${loop}p1"
sudo mount "${loop}p3" /tmp/shimmnt
sudo rm -rf "/tmp/shimmnt/usr/sbin/factory_install.sh"
sudo cp "factory_install.sh" "/tmp/shimmnt/usr/sbin/factory_install.sh"
sudo chmod +x "/tmp/shimmnt/usr/sbin/factory_install.sh"
sudo umount "${loop}p3"
sudo losetup -d "${loop}"
truncate_image "$shimbin"
echo "finished :D"
credits
