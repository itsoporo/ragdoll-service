"""Offline tests of the supply truck's arrival (shared/TruckRide, shared/Fringe, client/Truck), without Studio.   python tools/analysis/truck.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import luau_body

read = lambda *p: open(os.path.join(*p), encoding="utf-8").read()
src = read(luau_body.ROOT, "src", "client", "Truck.luau")
assert "]==]" not in src
for line in luau_body.dump("local TRUCK_SOURCE = [==[%s]==]\n%s" % (src, read(HERE, "truck.luau")), ["SupplyTruck", "FringeData", "TruckStreet"]):
    print("  ok   " + line)
