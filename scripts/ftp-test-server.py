"""An FTP server for the Windows trials: it needs pyftpdlib (and pyOpenSSL with a certificate).
   ftp-test-server.py PORT USER PASSWORD FOLDER [CERTIFICATE]     FOLDER "drives" names every disk as /c/, /d/...
   With a certificate, the data must continue the TLS session of the orders, as vsftpd, ProFTPD and FileZilla ask by default."""
import os, sys
from pyftpdlib.authorizers import DummyAuthorizer
from pyftpdlib.filesystems import AbstractedFS
from pyftpdlib.handlers import FTPHandler
from pyftpdlib.servers import ThreadedFTPServer

port, user, password, folder = int(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4]


class Still(AbstractedFS):
    def chdir(self, path):
        # pyftpdlib moves the whole process there and back. With two connections at once it can stay inside, and Windows
        # does not delete the folder where a process is.
        os.scandir(path).close()
        self.cwd = self.fs2ftp(path)


class Drives(Still):
    def ftp2fs(self, path):
        p = self.ftpnorm(path)
        return (p[1] + ':\\' + p[3:].replace('/', '\\')) if len(p) > 1 else 'C:\\'

    def fs2ftp(self, path):
        return '/' + path[0].lower() + '/' + path[3:].replace('\\', '/')

    def validpath(self, path):
        return True


handler = FTPHandler
if len(sys.argv) > 5:
    from OpenSSL import SSL
    from pyftpdlib.handlers import TLS_DTPHandler, TLS_FTPHandler

    class Continued(TLS_DTPHandler):
        def handle_ssl_established(self):
            if SSL._lib.SSL_session_reused(self.socket._ssl):
                self.cmd_channel.log('the data continues the TLS session')
                return super().handle_ssl_established()
            self.cmd_channel.log('the data does not continue the TLS session: refused')
            self.cmd_channel.respond('522 SSL connection failed: session reuse required')
            self.close()

    handler = TLS_FTPHandler
    handler.dtp_handler = Continued
    handler.certfile = sys.argv[5]
    handler.tls_control_required = handler.tls_data_required = True
handler.abstracted_fs = Still
if folder == 'drives':
    handler.abstracted_fs = Drives
    folder = 'C:\\'
people = DummyAuthorizer()
people.add_user(user, password, folder, perm='elradfmwMT')
handler.authorizer = people
if handler is not FTPHandler:
    handler.get_ssl_context().set_session_id(b'bt-trial')
print('ready', flush=True)
ThreadedFTPServer(('127.0.0.1', port), handler).serve_forever()
