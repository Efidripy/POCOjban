#!/usr/bin/python3
"""Tell media-hub the AppArmor label of a session-bus client.

This kernel has no AppArmor D-Bus mediation, so dbus-daemon cannot report a
client's label and media-hub aborts on the empty one. media-hub is pointed here
(MEDIA_HUB_MOCKED_DBUS) and gets the label the kernel has for the client's
process, so its own access rules keep applying. An unreadable label is an error,
never "unconfined".
"""
from gi.repository import Gio, GLib

NAME = 'com.pocojban.AppArmorLabel'
PATH = '/org/freedesktop/DBus'
XML = '''<node><interface name="org.freedesktop.DBus">
<method name="GetConnectionCredentials">
<arg type="s" direction="in"/><arg type="a{sv}" direction="out"/>
</method></interface></node>'''


def label_of(pid, proc='/proc'):
    with open(f'{proc}/{pid}/attr/current', 'rb') as file:
        label = file.read().rstrip(b'\n\0')
    if not label:
        raise OSError('empty AppArmor label')
    return label + b'\0'


def call(bus, _sender, _path, _interface, _method, args, invocation):
    try:
        pid = bus.call_sync('org.freedesktop.DBus', PATH, 'org.freedesktop.DBus',
                            'GetConnectionUnixProcessID', args, GLib.VariantType('(u)'),
                            Gio.DBusCallFlags.NONE, 2000, None).unpack()[0]
        label = GLib.Variant('ay', label_of(pid))
        invocation.return_value(GLib.Variant('(a{sv})', ({'LinuxSecurityLabel': label},)))
    except (GLib.Error, OSError) as error:
        invocation.return_dbus_error('com.pocojban.Error.NoLabel', str(error))


def main():
    loop = GLib.MainLoop()
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    bus.register_object(PATH, Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], call, None, None)
    # DO_NOT_QUEUE: if someone else holds the name, fail instead of waiting
    Gio.bus_own_name_on_connection(bus, NAME, Gio.BusNameOwnerFlags.DO_NOT_QUEUE,
                                   None, lambda *_: loop.quit())
    loop.run()
    raise SystemExit(1)


if __name__ == '__main__':
    main()
