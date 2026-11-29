**English** · [Русский](ru/LESSONS.md)

# Critical development lessons

These are general conclusions from local experiments. They explain the limitations and are not flashing instructions. Internal logs and phone data are not published here.

## A full boot image matters more than a short write

In experiments, a boot change crossed into the embedded AVB metadata area. Restoring a short image did not restore the entire tail of the partition, after which boot loops recurred. Restoring a full, verified working image restored Ubuntu boot.

Damage to the tail is a strong working hypothesis; there has been no direct comparison of all damaged bytes. Before another experiment, check the metadata location and obtain a full rollback image. `OKAY` from Fastboot confirms execution of the command, not a successful boot.

## A working Ubuntu boot and a stock Android boot serve different purposes

The manufacturer's stock firmware helped restore Android, but is not a rollback of the current Ubuntu state and its profile. The recovery kit must match the system to be restored. The existence of two slots alone does not prove that rollback is possible.

## Not every ADB device is the connected phone

Another network ADB device was detected on the workstation. A successful command without precise targeting gave false confirmation of access to the phone. Any hardware check must confirm the specific USB transport and target device.

## The diagnostic channel also needs verification

One emergency USB stage used GNU `timeout` syntax unsupported by the built-in BusyBox. The tool error looked like a lack of results from the next stage. Fixing the syntax did not prove that emergency ADB started. A separate one-time storage export over USB became a working way to obtain data for a copy.

## TUN can affect the kernel

Dual-stack TUN caused crashes and reboots with signs of a kernel network-path error. Successfully opening a website through a VPN does not prove stability. A temporary IPv4 restriction cannot be considered a final fix.

## Charging does not mean the battery percentage is correct

Power and measured voltage do not confirm that the fuel gauge works. If capacity is unknown, substituting a percentage does not solve the problem. Synthetic laboratory responses must not be passed to the real driver in place of a verified protocol.

## “Disabled” can return after reboot

The system service directory on Ubuntu Touch is synchronized with the image on every boot: ordinary service disabling does not persist. The service returned and extended boot from 29 to 91 seconds. Masking and service drop-ins persist; a change is considered accepted only after a reboot.

## A test tool can check the wrong path

An old GPS test used an obsolete interface and failed, although the location service uses another one. Before fixing something based on a test result, make sure it follows the same path as the system.

## A copy is ready after verification

File growth, completion of reading, and renaming do not prove integrity. Full size, matching hashes, and decryption verification are required. Successful file verification still does not replace a physical recovery test.
