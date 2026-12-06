# Peer malicioso de teste: responde todo GET com 50 copias da genese.
import http.server, sys
G="0|"+"0"*64+"|20261205000000|5|e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855|663404"
n=0
PORTA=int(sys.argv[1])
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        global n; n+=1
        b=('{"blocos":"'+",".join([G]*50)+'"}').encode()
        self.send_response(200); self.send_header("Content-Type","application/json"); self.send_header("Content-Length",str(len(b))); self.end_headers(); self.wfile.write(b)
    def log_message(self,*a): pass
http.server.HTTPServer(("127.0.0.1",PORTA),H).serve_forever()
