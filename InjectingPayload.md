# Injecting your own payload
Step 1. Download/build Str2pped Shim.

Step 2. Setup Loop Device
```sudo losetup -fP --show shim.bin
/dev/loop0
```
Step 3. Mount ROOT-A of shim
``sudo mount /dev/loop0p3 /mnt``

Step 4. Inject Payload
When you boot the shim it will run ``/usr/sbin/factory_install.sh``, get your script and name it ``factory_install.sh`` then remove the original factory_install and copy over the new one
```
sudo rm -rf /mnt/usr/sbin/factory_install.sh
sudo cp /scripts/factory_install.sh /mnt/usr/sbin/factory_install.sh
```

Step 5. Lastly make sure it is executable
``sudo chmod +x /mnt/usr/sbin/factory_install.sh``

Step 6. Unmount and remove loop device
```
sudo umount /dev/loop0p3
sudo losetup -d /dev/loop0p3
```
