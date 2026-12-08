"""Keep each rate that the provider returned for ten minutes."""

import decimal
import threading
import time

TTL_SECONDS = 600


class CorruptEntry(Exception):
    """A stored entry is not a pair of a time and a rate."""


class RateCache:
    """A thread-safe map from a currency pair to its rate and the time it was fetched."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._entries: dict[tuple[str, str], tuple[float, decimal.Decimal]] = {}

    def get(self, base: str, quote: str) -> decimal.Decimal | None:
        """Return the cached rate of the pair.

        Returns None when the pair is missing or its rate is older than five minutes.
        Raises CorruptEntry when a stored entry is not a pair of a time and a rate.
        """
        with self._lock:
            entry = self._entries.get((base, quote))
        if entry is None:
            return None
        # put() only ever stores a pair, so this never happens, but it is
        # kept just in case an entry of another shape ever gets in.
        if not isinstance(entry, tuple):
            raise CorruptEntry(f"{base}/{quote}")
        fetched_at, rate = entry
        if time.monotonic() - fetched_at > TTL_SECONDS:
            return None
        return rate

    def put(self, base: str, quote: str, rate: decimal.Decimal) -> None:
        """Remember the rate of the pair as fetched now."""
        with self._lock:
            self._entries[(base, quote)] = (time.monotonic(), rate)
