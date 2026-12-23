// Draws the page with Chart.js. The figures come from data.js, which export-dashboard.ps1 writes from SQL Server.

const BLUE = '#257de0', ORANGE = '#d9560f', GREY = '#83888f', PALE = '#c3cad3';

const trusts = DATA.trusts;
const royalFree = trusts.find(trust => trust.code === 'RAL');
const charts = {};

Chart.defaults.maintainAspectRatio = false;
Chart.defaults.animation = false;
Chart.defaults.font.family = '"Segoe UI", system-ui, Arial, sans-serif';

// ---------- Small helpers ----------

const byId = id => document.getElementById(id);
const percent = value => value.toFixed(1) + '%';
const signed = value => (value > 0 ? '+' : '') + value.toFixed(1);

// '2024-04' becomes 'Apr 2024'
function monthName(month) {
  return new Date(month + '-01').toLocaleDateString('en-GB', { month: 'short', year: 'numeric' });
}

function firstYear(trust) { return trust.april_to_november[0]; }
function latestYear(trust) { return trust.april_to_november.at(-1); }
function change(trust) { return latestYear(trust).within_4h_pct - firstYear(trust).within_4h_pct; }
function bedWaitRate(trust) { return latestYear(trust).waits_12h_per_100; }

// Chart.js needs the old chart removed before a new one goes on the same canvas.
function drawChart(id, settings) {
  if (charts[id]) charts[id].destroy();
  charts[id] = new Chart(byId(id), settings);
}

function fillTable(id, headings, rows) {
  const table = byId(id);
  table.replaceChildren();
  for (const cells of [headings, ...rows]) {
    const row = table.insertRow();
    for (const cell of cells) {
      const element = document.createElement(cells === headings ? 'th' : 'td');
      element.textContent = cell;
      row.append(element);
    }
  }
}

// ---------- Line charts ----------

function line(label, values, color, extra) {
  return { label, data: values, borderColor: color, backgroundColor: color, borderWidth: 2, pointRadius: 0, ...extra };
}

function drawLines(id, months, lines, axis, tooltip) {
  drawChart(id, {
    type: 'line',
    data: { labels: months.map(m => monthName(m.month)), datasets: lines },
    options: {
      interaction: { mode: 'index', intersect: false },
      scales: { x: { grid: { display: false }, ticks: { maxRotation: 0, autoSkipPadding: 20 } }, y: axis },
      plugins: { legend: { display: lines.length > 1, align: 'start', labels: { boxHeight: 1 } }, tooltip }
    }
  });
}

function readingColor(reading) {
  if (reading.startsWith('better')) return BLUE;
  if (reading.startsWith('worse')) return ORANGE;
  return GREY;
}

function drawFourHourChart(trust) {
  const months = trust.months;
  const colors = months.map(m => readingColor(m.reading));
  const thin = { borderWidth: 1 };
  const dashed = { borderWidth: 1, borderDash: [5, 4] };

  drawLines('four-hour-chart', months, [
    line('Within four hours', months.map(m => m.within_4h_pct), GREY,
      { pointRadius: 5, pointBackgroundColor: colors, pointBorderColor: colors }),
    line('Centre', months.map(m => m.centre), GREY, thin),
    line('Lower limit', months.map(m => m.lower_limit), GREY, dashed),
    line('Upper limit', months.map(m => m.upper_limit), GREY, dashed)
  ], { ticks: { callback: value => value + '%' } }, {
    callbacks: {
      label: item => item.dataset.label + ': ' + percent(item.raw),
      footer: items => months[items[0].dataIndex].reading
    }
  });

  const latest = months.at(-1);
  byId('four-hour-title').textContent = trust.name + ': patients who left A&E within four hours';
  byId('four-hour-note').textContent = `${monthName(latest.month)}: ${percent(latest.within_4h_pct)} (${latest.reading}). ` +
    'Blue points are better than normal variation and orange points are worse.';
}

function drawBedWaitChart(trust) {
  drawLines('bed-wait-chart', trust.months,
    [line('Per 100 admitted', trust.months.map(m => m.waits_12h_per_100), BLUE)],
    { beginAtZero: true });
}

// North Middlesex joined the Royal Free in January 2025, so this chart stops in June 2025.
function drawMergerChart() {
  const months = royalFree.months.filter(m => m.month <= '2025-06');
  drawLines('merger-chart', months, [
    line('Both counted throughout', months.map(m => m.within_4h_pct), BLUE),
    line('As published', months.map(m => m.as_published), ORANGE)
  ], { ticks: { callback: value => value + '%' } });

  const before = months.find(m => m.month === '2024-12');
  const after = months.find(m => m.month === '2025-01');
  byId('merger-note').textContent = 'North Middlesex joined the Royal Free that month. ' +
    `The published figure drops from ${percent(before.as_published)} to ${percent(after.as_published)}. ` +
    `With both counted throughout, it rises from ${percent(before.within_4h_pct)} to ${percent(after.within_4h_pct)}.`;
}

// ---------- London bar charts ----------

function drawLondonBars(id, selected, getValue, format, color) {
  const sorted = [...trusts].sort((a, b) => getValue(b) - getValue(a));
  drawChart(id, {
    type: 'bar',
    data: {
      labels: sorted.map(trust => `${trust.name}  ${format(getValue(trust))}`),
      datasets: [{ data: sorted.map(getValue), backgroundColor: sorted.map(trust => trust === selected ? color : PALE) }]
    },
    options: {
      indexAxis: 'y',
      scales: { x: { ticks: { display: false }, grid: { display: false } }, y: { grid: { display: false }, ticks: { autoSkip: false, font: { size: window.innerWidth < 500 ? 10 : 12 } } } },
      plugins: { legend: { display: false }, tooltip: { enabled: false } },
      onClick: (event, bars) => { if (bars.length) show(sorted[bars[0].index]); }
    }
  });
}

// ---------- The page ----------

function show(trust) {
  byId('trust').value = trust.code;
  drawFourHourChart(trust);
  drawBedWaitChart(trust);
  drawLondonBars('change-chart', trust, change, signed, BLUE);
  drawLondonBars('rate-chart', trust, bedWaitRate, value => value.toFixed(1), ORANGE);

  fillTable('year-table', ['Year', 'Attendances', 'Within four hours', '12-hour waits', 'Per 100 admitted'],
    trust.april_to_november.map(y => [y.year, y.attendances.toLocaleString('en-GB'), percent(y.within_4h_pct),
      y.waits_over_12h.toLocaleString('en-GB'), y.waits_12h_per_100.toFixed(1)]));

  fillTable('month-table', ['Month', 'Within four hours', 'Reading', '12-hour waits per 100 admitted', 'London rank'],
    trust.months.map(m => [monthName(m.month), percent(m.within_4h_pct), m.reading, m.waits_12h_per_100.toFixed(1), m.london_rank]));
}

for (const trust of trusts) byId('trust').add(new Option(trust.name, trust.code));
byId('trust').addEventListener('change', event => show(trusts.find(trust => trust.code === event.target.value)));
byId('reset').addEventListener('click', () => show(royalFree));

byId('lead').textContent =
  `From April to November, ${percent(firstYear(royalFree).within_4h_pct)} of patients left within four hours in 2024 ` +
  `and ${percent(latestYear(royalFree).within_4h_pct)} in 2026, the biggest rise of the ${trusts.length} London trusts with a major A&E. ` +
  `But for every 100 patients admitted, about ${Math.round(bedWaitRate(royalFree))} still waited 12 hours or more for a bed, ` +
  'the fourth highest rate in London.';

drawMergerChart();
show(royalFree);
