#!/usr/bin/env python3
"""Look after the microphone FIFO for as long as this process runs (root).

Size: qtubuntu-camera gives up writing audio if the Android recorder does not
read for a second; with the default 64 KB that happens at the start of a
recording, the clip loses its sound and stopping it hangs the camera app. A
pipe's size lasts only while somebody holds it open, hence this holder.

Backlog: the app writes sound as soon as record() is pressed, but the recorder
starts reading only after the camera has reconfigured (~1.2 s). That old sound
then opens the clip and everything is heard late. So when the recorder takes its
first bytes, throw away what is still waiting.
"""
import array
import fcntl
import os
import select
import sys
import termios
import time

F_SETPIPE_SZ = 1031
SIZE = 512 * 1024  # 5 s of 48 kHz 16-bit mono
BACKLOG = 32 * 1024  # more than this waiting means nobody was reading


class Backlog:
    """Decide from the fill level alone when the recorder has just started."""

    def __init__(self):
        self.level, self.armed = 0, True

    def started(self, level, closed):
        """True once per recording: at the first read from a piled-up pipe."""
        fell = level < self.level
        if closed:  # the app closed the pipe: the next reader is a new recording
            self.armed, fell = True, False
        piled = self.level >= BACKLOG
        self.level = level
        if not (fell and self.armed):
            return False
        # any read ends the wait, so a stall in mid-recording drops nothing
        self.armed = False
        return piled


def waiting(fd):
    count = array.array("i", [0])
    fcntl.ioctl(fd, termios.FIONREAD, count)
    return count[0]


def drain(fd):
    """Read away what waits now, in whole 16-bit stereo frames."""
    left = total = waiting(fd) & ~3
    while left:
        try:
            got = len(os.read(fd, left))
        except BlockingIOError:
            break
        if not got:
            break
        left -= got
    return total - left


def main(path):
    fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
    print("micshm buffer", fcntl.fcntl(fd, F_SETPIPE_SZ, SIZE), flush=True)
    state = Backlog()
    writer = select.poll()
    writer.register(fd, select.POLLIN)
    seen, moved = 0, 0.0
    while True:
        closed = any(event & select.POLLHUP for _, event in writer.poll(0))
        if state.started(waiting(fd), closed):
            print("micshm dropped", drain(fd), "bytes of old sound", flush=True)
            state.level = waiting(fd)
        # Look often only while sound is piling up unread. Leftovers of the last
        # recording stay in the pipe for hours and must not keep us spinning.
        now = time.monotonic()
        if state.level != seen:
            seen, moved = state.level, now
        fast = state.armed and state.level >= BACKLOG and now - moved < 0.5
        time.sleep(0.003 if fast else 0.05)


if __name__ == "__main__":
    main(sys.argv[1])
