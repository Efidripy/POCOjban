#!/usr/bin/env python3
"""Keep the microphone FIFO's buffer large for as long as this process runs.

qtubuntu-camera gives up writing audio if the Android recorder does not read for
a second; with the default 64 KB that happens at the start of a recording, the
clip loses its sound and stopping it hangs the camera app. A pipe's size lasts
only while somebody holds it open, hence this holder. It never reads.
"""
import fcntl
import os
import signal
import sys

F_SETPIPE_SZ = 1031
SIZE = 512 * 1024  # 5 s of 48 kHz 16-bit mono

fd = os.open(sys.argv[1], os.O_RDONLY | os.O_NONBLOCK)
print("micshm buffer", fcntl.fcntl(fd, F_SETPIPE_SZ, SIZE), flush=True)
signal.pause()
