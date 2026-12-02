# [FEAUCHE] Silent fallback prober: opens N non-REALITY connections to HOST:443,
# sends a plain HTTP request (forwarded by REALITY to dest), reads until the
# server's FIN and then holds the socket open without ever closing it.
import socket, sys, time
host, n, hold = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
socks, got_eof = [], 0
for _ in range(n):
    s = socket.create_connection((host, 443), timeout=10)
    s.sendall(b"GET / HTTP/1.1\r\nHost: dest.local\r\n\r\n")
    socks.append(s)
for s in socks:
    try:
        while s.recv(65536):
            pass
        got_eof += 1
    except OSError:
        pass
print(f"opened={n} got_server_fin={got_eof}; holding {hold}s", flush=True)
time.sleep(hold)
