"""A bad internet connection for the room server tests: python tcp_slow.py LISTEN TARGET DELAY_MS JITTER_MS STALL_PERCENT SECONDS
Everything arrives late and unevenly, and now and then nothing comes through for 0.4 s (a lost packet on TCP)."""
import asyncio, random, sys
listen, target, delay, jitter, stall, seconds = [float(a) for a in sys.argv[1:7]]

async def pump(reader, writer):
	queue = asyncio.Queue()
	loop = asyncio.get_running_loop()
	async def read():
		due = 0.0
		while True:
			data = await reader.read(65536)
			late = (delay + random.random() * jitter) / 1000 + (0.4 if random.random() * 100 < stall else 0)
			due = max(due, loop.time() + late)
			await queue.put((due, data))
			if not data:
				return
	task = asyncio.create_task(read())
	try:
		while True:
			due, data = await queue.get()
			await asyncio.sleep(max(0, due - loop.time()))
			if not data:
				break
			writer.write(data)
			await writer.drain()
	except OSError:
		pass
	task.cancel()
	writer.close()

async def meet(reader, writer):
	r, w = await asyncio.open_connection("127.0.0.1", int(target))
	await asyncio.gather(pump(reader, w), pump(r, writer), return_exceptions=True)

async def main():
	await asyncio.start_server(meet, "127.0.0.1", int(listen))
	await asyncio.sleep(seconds)
asyncio.run(main())
