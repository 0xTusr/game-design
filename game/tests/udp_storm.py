"""A bad internet connection on this PC: passes UDP packets on late, out of order, twice or not at all.
python udp_storm.py LISTEN_PORT TARGET_PORT DELAY_MS JITTER_MS LOSS_PERCENT SECONDS"""
import heapq, random, select, socket, sys, time
listen, target, delay, jitter, loss, seconds = (int(x) for x in sys.argv[1:7])
random.seed(7)
front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); front.bind(("127.0.0.1", listen))
backs, waiting, count, end = {}, [], 0, time.time() + seconds
while time.time() < end:
    now = time.time()
    while waiting and waiting[0][0] <= now:
        _, _, out, data, to = heapq.heappop(waiting)
        try: out.sendto(data, to)
        except OSError: pass
    pause = min(0.01, max(0.0, waiting[0][0] - now)) if waiting else 0.01
    for sock in select.select([front] + [b for b in backs.values()], [], [], pause)[0]:
        try: data, who = sock.recvfrom(65535)
        except OSError: continue
        if sock is front:
            if who not in backs:
                backs[who] = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); backs[who].bind(("127.0.0.1", 0))
            out, to = backs[who], ("127.0.0.1", target)
        else:
            out, to = front, next(w for w, b in backs.items() if b is sock)
        for copy in range(2 if random.random() < 0.02 else 1):
            if random.random() * 100 < loss: continue
            count += 1
            heapq.heappush(waiting, (now + max(0, delay + random.uniform(-jitter, jitter)) / 1000, count, out, data, to))
print("storm: passed on", count, "packets")
