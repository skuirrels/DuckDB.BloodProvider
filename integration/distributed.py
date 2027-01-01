"""Independent DuckDB hosts. Start each race only once all catalogs are attached."""
import os
import select
import subprocess
import sys
from contextlib import ExitStack


if sys.platform == "darwin" and "BLOOD_DUCKDB_LIB_DIR" in os.environ:
    os.environ["DYLD_LIBRARY_PATH"] = os.environ["BLOOD_DUCKDB_LIB_DIR"]


def race(role, count):
    with ExitStack() as stack:
        workers = []
        for _ in range(count):
            p = subprocess.Popen([sys.argv[1], role], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
            stack.enter_context(p)
            stack.callback(p.kill)
            workers.append(p)
        for worker in workers:
            if not select.select([worker.stdout], [], [], 90)[0]:
                raise TimeoutError(f"{role} timed out attaching the catalog")
            if worker.stdout.readline().strip() != "ready":
                raise RuntimeError(f"{role} failed to attach")
        for worker in workers:
            worker.stdin.close()
        values = []
        for worker in workers:
            worker.wait(timeout=90)
            if worker.returncode:
                raise RuntimeError(f"{role} failed with {worker.returncode}")
            values.extend(map(int, worker.stdout))
        return values


subprocess.run([sys.argv[1], "init"], check=True, timeout=90)
keys = race("writer", 6)
if len(keys) != 72 or len(set(keys)) != len(keys) or min(keys) <= 1:
    raise RuntimeError(f"Invalid concurrent HiLo reservations {keys}")
print("Six writers reserved 72 distinct keys")
tracked = list(map(int, subprocess.check_output([sys.argv[1], "tracked"], text=True, timeout=90).splitlines()))
if len(tracked) != 5 or len(set(tracked)) != 5 or min(tracked) <= max(keys):
    raise RuntimeError(f"Tracked keys overlap reservations {tracked}")
print("Five tracked writes received new keys after concurrent reservations")
if sum(race("migrate", 4)) != 2:
    raise RuntimeError("Concurrent migration applied the wrong number of operations")
subprocess.run([sys.argv[1], "read"], check=True, timeout=90)
print("Four migrators applied both migrations exactly once, read-only reopen passed")
