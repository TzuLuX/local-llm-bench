def parse_duration(text):
    """Parse strings like '1h30m', '45m', '2h' or '90s' into seconds."""
    total = 0
    number = ""
    for ch in text.strip().lower():
        if ch.isdigit():
            number += ch
        elif ch in "hms" and number:
            total += int(number) * {"h": 3600, "m": 60, "s": 1}[ch]
            number = ""
        else:
            raise ValueError(f"invalid duration: {text!r}")
    if number:
        raise ValueError(f"invalid duration: {text!r}")
    return total


def longest(entries):
    """Return the name of the (name, duration_text) entry with the longest duration."""
    return max(entries, key=lambda entry: parse_duration(entry[1]))[0]
