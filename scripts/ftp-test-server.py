"""An FTP server for the Windows trials: it needs pyftpdlib (and pyOpenSSL with a certificate).
   ftp-test-server.py PORT USER PASSWORD FOLDER [CERTIFICATE]     FOLDER "drives" names every disk as /c/, /d/..."""
import os, sys
from pyftpdlib.authorizers import DummyAuthorizer
from pyftpdlib.filesystems import AbstractedFS
from pyftpdlib.handlers import FTPHandler, TLS_FTPHandler
from pyftpdlib.servers import ThreadedFTPServer

port, user, password, folder = int(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4]


class Drives(AbstractedFS):
    def ftp2fs(self, path):
        p = self.ftpnorm(path)
        return (p[1] + ':\\' + p[3:].replace('/', '\\')) if len(p) > 1 else 'C:\\'

    def fs2ftp(self, path):
        return '/' + path[0].lower() + '/' + path[3:].replace('\\', '/')

    def validpath(self, path):
        return True


handler = FTPHandler
if len(sys.argv) > 5:
    handler = TLS_FTPHandler
    handler.certfile = sys.argv[5]
    handler.tls_control_required = handler.tls_data_required = True
if folder == 'drives':
    handler.abstracted_fs = Drives
    folder = 'C:\\'
people = DummyAuthorizer()
people.add_user(user, password, folder, perm='elradfmwMT')
handler.authorizer = people
print('ready', flush=True)
ThreadedFTPServer(('127.0.0.1', port), handler).serve_forever()
