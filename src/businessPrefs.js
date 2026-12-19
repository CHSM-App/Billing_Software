'use strict';

const { sql } = require('./db');

/**
 * Shop-wide app preferences (migration 083): the billing screen's
 * major-category order, and the print paper sizes / kitchen auto-print.
 * A NULL column (never saved) comes back as null, and the app then keeps
 * whatever the device has locally.
 */

const PAPER = ['mm58', 'mm80', 'mm112', 'a5', 'a4'];
const THERMAL = ['mm58', 'mm80', 'mm112'];
const ORDER_MAX = 200;
const NAME_MAX = 100; // items.major_category is NVARCHAR(100)

/** businesses row → the prefs fields sent at login, /license and PUT /prefs. */
function parse(row) {
  let order = null;
  try {
    const v = row.major_category_order ? JSON.parse(row.major_category_order) : null;
    if (Array.isArray(v)) order = v.filter((s) => typeof s === 'string');
  } catch { /* bad JSON = never saved */ }
  return {
    major_category_order: order,
    paper_size: PAPER.includes(row.paper_size) ? row.paper_size : null,
    kitchen_paper_size: THERMAL.includes(row.kitchen_paper_size) ? row.kitchen_paper_size : null,
    kitchen_auto_print: row.kitchen_auto_print == null ? null : !!row.kitchen_auto_print,
  };
}

/**
 * Validate a PUT /prefs body. Only the keys present are changed. Returns
 * { status, error } or { cols: [[column, sqlType, value], ...] }.
 * The category order is the owner's to arrange (the app only offers the drag
 * to owners); the printer options can be set by whoever sets up the printer.
 */
function normalize(body, role) {
  const b = body && typeof body === 'object' && !Array.isArray(body) ? body : {};
  const cols = [];
  if (b.major_category_order !== undefined) {
    if (role !== 'owner') return { status: 403, error: 'Owner access required' };
    const o = b.major_category_order;
    if (!Array.isArray(o) || o.length > ORDER_MAX ||
        o.some((s) => typeof s !== 'string' || s.length > NAME_MAX)) {
      return { status: 400, error: 'major_category_order must be a list of category names' };
    }
    cols.push(['major_category_order', sql.NVarChar(sql.MAX), JSON.stringify(o)]);
  }
  if (b.paper_size !== undefined) {
    if (!PAPER.includes(b.paper_size)) return { status: 400, error: 'Invalid paper_size' };
    cols.push(['paper_size', sql.NVarChar(10), b.paper_size]);
  }
  if (b.kitchen_paper_size !== undefined) {
    if (!THERMAL.includes(b.kitchen_paper_size)) {
      return { status: 400, error: 'Invalid kitchen_paper_size' };
    }
    cols.push(['kitchen_paper_size', sql.NVarChar(10), b.kitchen_paper_size]);
  }
  if (b.kitchen_auto_print !== undefined) {
    if (typeof b.kitchen_auto_print !== 'boolean') {
      return { status: 400, error: 'kitchen_auto_print must be true or false' };
    }
    cols.push(['kitchen_auto_print', sql.Bit, b.kitchen_auto_print]);
  }
  if (cols.length === 0) return { status: 400, error: 'Nothing to save' };
  return { cols };
}

module.exports = { parse, normalize };
