"""The pull of DESIGN.md ("The pull") against made-up hands: python design/art/surprises/gum/feel_check.py
The one promise: nobody gets the gum out in less than SECS, and any fair hand gets it out in one go."""
import math

SECS, DEAD, FULL, FEET = 4.2, .08, .5, 3  # as in Shared.surprises.Gum and client/surprises/Gum


def play(hand, fps, limit=60):
    """hand(t since the press) -> studs of drag. Out after so many seconds (None: never), and when each strand snapped."""
    p, t, pops = 0.0, 0.0, []
    while t < limit:
        t += 1 / fps
        was, p = p, p + min(max((hand(t) - DEAD) / (FULL - DEAD), 0), 1) / fps / SECS
        if math.floor(p * FEET + 1e-9) > math.floor(was * FEET + 1e-9):
            pops.append(round(t, 1))
        if p >= 1 - 1e-6:
            return t, pops
    return None, pops


CASES = {
    "steady, 0.25 studs/s": lambda t: .25 * t, "steady 0.41": lambda t: .41 * t, "brisk 1.2": lambda t: 1.2 * t, "yank, holds on": lambda t: 10 * t,
    "shaky finger": lambda t: max(0, .41 * t + .12 * math.sin(t * 9)), "circles on the spot": lambda t: .4 * abs(math.sin(t * 3)),
    "half a stick": lambda t: 7.7 * .17 * t, "click": lambda t: 0,
}
if __name__ == "__main__":
    for name, hand in CASES.items():
        for fps in (60, 20):
            out, pops = play(hand, fps)
            print("%-26s @%d %7s  %s" % (name, fps, "%.1f s" % out if out else "never", pops))
            assert not out or out >= SECS - .01, "too fast"
            assert (out is None) == (name == "click"), name
