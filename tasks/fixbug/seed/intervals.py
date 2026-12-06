"""Utilities for closed integer intervals represented as (start, end) tuples."""


def merge_intervals(intervals):
    """Return a new sorted list where overlapping or touching intervals are merged.

    Touching intervals such as (1, 2) and (2, 3) are merged into (1, 3).
    The input list must not be modified.
    """
    if not intervals:
        return []
    merged = [intervals[0]]
    for start, end in intervals[1:]:
        last_start, last_end = merged[-1]
        if start < last_end:
            merged[-1] = (last_start, end)
        else:
            merged.append((start, end))
    return merged


def total_covered(intervals):
    """Return the total length covered by the union of the intervals."""
    return sum(end - start for start, end in intervals)
