jest.mock('../../src/db', () => require('../helpers/db').makeDbMock().mockPool);
const { pickTable, visitDue, istDay, median, render, DEFAULT_TEMPLATES } = require('../../src/engagement');

const S = { yearly_on: true, miss_you_on: true, miss_you_fallback_days: 45, yearly_days_before: 14 };
const NOW = new Date('2027-06-15T06:00:00Z');
const daysAgo = (n) => new Date(NOW.getTime() - n * 864e5);

test('median', () => {
  expect(median([5, 1, 3])).toBe(3);
  expect(median([1, 2, 3, 10])).toBe(2.5);
});

test('istDay rolls over at 18:30 UTC', () => {
  expect(istDay(new Date('2027-06-15T18:29:00Z')).toISOString()).toBe('2027-06-15T00:00:00.000Z');
  expect(istDay(new Date('2027-06-15T18:31:00Z')).toISOString()).toBe('2027-06-16T00:00:00.000Z');
});

test('render fills placeholders and leaves other text alone', () => {
  expect(render('Hi {name} from {shop}, {points} pts {x}', { name: 'Asha', shop: 'Vittam', points: 5 }))
    .toBe('Hi Asha from Vittam, 5 pts {x}');
  expect(Object.keys(DEFAULT_TEMPLATES).sort()).toEqual(['anniversary', 'birthday', 'miss_you', 'new_dish', 'regular', 'yearly']);
});

describe('visitDue', () => {
  test('recent visitor: nothing', () => {
    expect(visitDue([daysAgo(10), daysAgo(40)], NOW, S)).toBeNull();
  });

  test('one visit: miss-you only after the fallback days', () => {
    expect(visitDue([daysAgo(44)], NOW, S)).toBeNull();
    const d = visitDue([daysAgo(46)], NOW, S);
    expect(d.kind).toBe('miss_you');
    expect(d.key).toMatch(/^miss:\d{4}-\d{2}-\d{2}$/);
  });

  test('a weekly regular is missed much sooner than 45 days', () => {
    const visits = [7, 14, 21, 28, 35].map((n) => daysAgo(n + 25)); // last visit 32 days ago, gaps of 7
    expect(visitDue(visits, NOW, S).kind).toBe('miss_you'); // threshold max(21, 10.5)=21
  });

  test('a monthly customer is not missed at 40 days (their gap is 30 → threshold 45)', () => {
    const visits = [0, 30, 60, 90].map((n) => daysAgo(n + 40));
    expect(visitDue(visits, NOW, S)).toBeNull();
    expect(visitDue([0, 30, 60, 90].map((n) => daysAgo(n + 46)), NOW, S).kind).toBe('miss_you');
  });

  test('nothing after a year away', () => {
    expect(visitDue([daysAgo(400)], NOW, S)).toBeNull();
  });

  test('yearly visitor is invited 14 days before the anniversary of the last visit, not "missed"', () => {
    const visits = [daysAgo(365 + 350), daysAgo(350)]; // 350 days ago, gap 365 → expected in 15 days
    expect(visitDue(visits, NOW, S)).toBeNull();                      // 15 days out: not yet
    const d = visitDue([daysAgo(365 + 352), daysAgo(352)], NOW, S);   // 13 days out
    expect(d.kind).toBe('yearly');
    expect(d.key).toBe('yearly:2027');
    expect(visitDue([daysAgo(365 + 200), daysAgo(200)], NOW, S)).toBeNull(); // months early
  });

  test('switched-off automations are skipped', () => {
    expect(visitDue([daysAgo(60)], NOW, { ...S, miss_you_on: false })).toBeNull();
  });

  test('two bills on one day are one visit', () => {
    expect(visitDue([daysAgo(10), daysAgo(10)], NOW, S)).toBeNull();
  });
});

describe('pickTable', () => {
  test('needs 3+ visits and at least half of table visits', () => {
    expect(pickTable([{ table_number: 'T4', n: 3 }, { table_number: 'T1', n: 1 }])).toBe('T4');
    expect(pickTable([{ table_number: 'T4', n: 2 }])).toBeNull();
    expect(pickTable([{ table_number: 'T4', n: 3 }, { table_number: 'T1', n: 3 }, { table_number: 'T2', n: 1 }])).toBeNull();
    expect(pickTable([])).toBeNull();
  });
  test('render fills table, item and category', () => {
    expect(render('{item} in {category}, table {table}', { item: 'Paneer', category: 'Starters', table: 'T4' }))
      .toBe('Paneer in Starters, table T4');
  });
});

describe('business-type defaults', () => {
  const e = require('../../src/engagement');
  test('restaurant new dish goes to everyone, retail wording has no table/dish', () => {
    expect(e.isRestaurant('restaurant_with_tables')).toBe(true);
    expect(e.isRestaurant('retail')).toBe(false);
    expect(e.defaultsFor('restaurant_no_tables').new_dish).toMatch(/Come and try/);
    expect(e.defaultsFor('retail').new_dish).not.toMatch(/dish/);
    expect(e.recommendedFor('retail').new_dish_on).toBe(false);
    expect(e.recommendedFor('restaurant_with_tables').new_dish_on).toBe(true);
  });
  test('render fills {bonus}', () => {
    expect(e.render('{bonus} pts', { bonus: 100 })).toBe('100 pts');
  });
});

describe('offers', () => {
  const { describe: say, markUsed } = require('../../src/offers');
  test('describe', () => {
    expect(say('percent', 10, 0)).toBe('10% off');
    expect(say('percent', 10, 150)).toBe('10% off (up to ₹150)');
    expect(say('flat', 100, 150)).toBe('₹100 off');
  });
  test('markUsed without an offer or phone does nothing and never queries', async () => {
    const runner = { request: jest.fn() };
    expect(await markUsed(runner, 'b', 'bill', undefined, '9876543210')).toBe(false);
    expect(await markUsed(runner, 'b', 'bill', 'o1', null)).toBe(false);
    expect(runner.request).not.toHaveBeenCalled();
  });
});

describe('startScheduler', () => {
  const e = require('../../src/engagement');
  const saved = { ...process.env };
  afterEach(() => { process.env = { ...saved }; });
  it('is off outside production unless forced on', () => {
    delete process.env.ENGAGEMENT_SCHEDULER;
    process.env.NODE_ENV = 'development';
    expect(e.startScheduler()).toBeNull();
  });
  it('is off when forced off, even in production', () => {
    process.env.NODE_ENV = 'production';
    process.env.ENGAGEMENT_SCHEDULER = 'off';
    expect(e.startScheduler()).toBeNull();
  });
  it('starts in production', () => {
    delete process.env.ENGAGEMENT_SCHEDULER;
    process.env.NODE_ENV = 'production';
    const t = e.startScheduler();
    expect(t).not.toBeNull();
    clearInterval(t);
  });
});
