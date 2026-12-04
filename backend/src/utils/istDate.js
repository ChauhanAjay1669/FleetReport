const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;

function toIstDate(date = new Date()) {
  return new Date(date.getTime() + IST_OFFSET_MS);
}

function getIstDateKey(date = new Date()) {
  const ist = toIstDate(date);
  const y = ist.getUTCFullYear();
  const m = String(ist.getUTCMonth() + 1).padStart(2, '0');
  const d = String(ist.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function getIstMonthPrefix(rawMonth) {
  if (rawMonth && /^\d{4}-\d{2}$/.test(String(rawMonth).trim())) {
    return String(rawMonth).trim();
  }
  return getIstDateKey().slice(0, 7);
}

module.exports = { getIstDateKey, getIstMonthPrefix };
