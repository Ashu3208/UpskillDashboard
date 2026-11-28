-- Stable fixture UUIDs allow repeatable imports. New application rows get database-generated UUIDs.
DO $$
DECLARE
  main_center constant uuid := '11a54086-b765-417f-818b-e8de1cb2c394';
  aisha constant uuid := 'd5072e09-5962-45d7-9124-199fedfeacbb';
  rohan constant uuid := '5c660bdb-84c6-4275-b2b5-e470934f3ba5';
  priya constant uuid := 'fe89c039-2b01-430d-bb05-b20b634fc20e';
  web_foundations constant uuid := '1d89413c-dd8e-45ab-ae65-15579995d77d';
  javascript_essentials constant uuid := '384ee0b8-3c5f-430f-8b9f-16501b2e8a0c';
  react_basics constant uuid := '28c890ed-9746-4ea1-8c7e-846303fc113c';
  sql_fundamentals constant uuid := 'e63ce10d-cf9a-4bcd-8d17-62542aa335a1';
  building_dashboards constant uuid := 'f08811ff-d764-4b27-b036-78973978275a';
  user_research constant uuid := 'cc0aa619-28ba-4b7f-99e6-44fcb0c6e7e6';
BEGIN
  insert into public.centers (id, name) values
    (main_center, 'Main Center')
  on conflict do nothing;

  insert into public.students (id, name, center_id) values
    (aisha, 'Aisha Rahman', main_center),
    (rohan, 'Rohan Mehta', main_center),
    (priya, 'Priya Nair', main_center)
  on conflict do nothing;

  insert into public.skills (slug) values
    ('css'),
    ('dashboards'),
    ('data'),
    ('frontend'),
    ('html'),
    ('javascript'),
    ('product'),
    ('react'),
    ('sql'),
    ('user-research')
  on conflict do nothing;

  insert into public.courses (id, title, total_lessons) values
    (web_foundations, 'Web Foundations', 12),
    (javascript_essentials, 'JavaScript Essentials', 12),
    (react_basics, 'React Basics', 16),
    (sql_fundamentals, 'SQL Fundamentals', 10),
    (building_dashboards, 'Building Dashboards', 12),
    (user_research, 'User Research 101', 10)
  on conflict do nothing;

  insert into public.course_skills (course_id, skill_id)
  select pairs.course_id, skills.id
  from (values
    (web_foundations, 'html'),
    (web_foundations, 'css'),
    (web_foundations, 'frontend'),
    (javascript_essentials, 'javascript'),
    (javascript_essentials, 'frontend'),
    (react_basics, 'react'),
    (react_basics, 'frontend'),
    (sql_fundamentals, 'sql'),
    (sql_fundamentals, 'data'),
    (building_dashboards, 'dashboards'),
    (building_dashboards, 'sql'),
    (user_research, 'user-research'),
    (user_research, 'product')
  ) as pairs(course_id, slug)
  join public.skills on skills.slug = pairs.slug
  on conflict do nothing;

  insert into public.course_prerequisites (course_id, prerequisite_id) values
    (javascript_essentials, web_foundations),
    (react_basics, javascript_essentials),
    (building_dashboards, sql_fundamentals)
  on conflict do nothing;

  insert into public.student_goals (student_id, skill_id)
  select pairs.student_id, skills.id
  from (values
    (aisha, 'react'),
    (aisha, 'frontend'),
    (rohan, 'sql'),
    (rohan, 'dashboards'),
    (priya, 'product'),
    (priya, 'user-research')
  ) as pairs(student_id, slug)
  join public.skills on skills.slug = pairs.slug
  on conflict do nothing;

  insert into public.enrollments (student_id, course_id, enrolled_at, completed_lessons) values
    (aisha, web_foundations, '2026-08-12T09:00:00+05:30', 12),
    (aisha, javascript_essentials, '2026-08-28T09:00:00+05:30', 10),
    (aisha, react_basics, '2026-09-15T09:00:00+05:30', 4),
    (rohan, sql_fundamentals, '2026-07-20T10:00:00+05:30', 10),
    (rohan, building_dashboards, '2026-09-01T10:00:00+05:30', 3),
    (priya, user_research, '2026-09-10T11:00:00+05:30', 5)
  on conflict do nothing;

  insert into public.learning_activity (student_id, course_id, occurred_at) values
    (aisha, web_foundations, '2026-09-14T18:00:00+05:30'),
    (aisha, javascript_essentials, '2026-10-04T20:15:00+05:30'),
    (aisha, react_basics, '2026-10-05T12:00:00+05:30'),
    (rohan, sql_fundamentals, '2026-08-30T17:00:00+05:30'),
    (rohan, building_dashboards, '2026-09-28T16:40:00+05:30'),
    (priya, user_research, '2026-10-03T21:10:00+05:30')
  on conflict do nothing;
END;
$$;

-- Initial lesson articles. Administrators can edit their copies in the course reader.
WITH articles(course_id, position, title, duration_minutes, body) AS (
  -- Web Foundations
  SELECT '1d89413c-dd8e-45ab-ae65-15579995d77d'::uuid, lesson.* FROM (VALUES
    (1, 'From a URL to a page', 4, $article$Open a page with the browser's Network panel visible. The first request usually asks for a document. The server sends back a status, headers and a body. A successful HTML response gives the browser instructions for building the page. A stylesheet or image mentioned in that document can trigger another request.

**Follow the trail.** In the Network panel, select the document and find its status and content type. Then select a stylesheet. Compare its URL with the path in the document's `<link>` element. A missing stylesheet can leave a perfectly readable page with plain styling. The two requests succeed or fail independently.$article$),
    (2, 'Give a lesson a document structure', 4, $article$A learner should be able to skim an outline before reading every paragraph. Give the page a descriptive title for the browser tab and a visible heading for the reader. Use a second-level heading when a new section begins.

```html
<title>Web Foundations · Upskill</title>
<main>
  <h1>Web Foundations</h1>
  <p>Build your first accessible lesson page.</p>
  <h2>Before you start</h2>
  <p>Open a text editor and a browser.</p>
</main>
```

**Edit the outline.** Add a section called “What you'll build” and a short paragraph beneath it. Read just the headings aloud. Together they should explain what the page contains.$article$),
    (3, 'Links that lead somewhere', 3, $article$A learner reading a long lesson might want to skip to the exercise. Give the destination a unique ID and use a link whose fragment matches it.

```html
<a href="#practice">Jump to the exercise</a>
<!-- The explanation goes here. -->
<h2 id="practice">Exercise: outline a page</h2>
```

An ID identifies a location within this document. A relative path such as `./schedule.html` resolves against the document URL and can take the reader to another file. Link text should make sense when someone reads it on its own.

**Try it.** Make the page long enough to scroll. Activate the link with Enter, then use the browser's Back button to return to the previous location.$article$),
    (4, 'Write image descriptions in context', 4, $article$Imagine a lesson showing two layouts side by side. The illustration explains a change, so describe the difference a learner needs to notice.

```html
<img src="layouts.png"
     alt="On a phone the outline sits above the article. On a laptop they sit side by side.">
```

If a decorative flourish adds nothing to the lesson, use `alt=""` so screen readers can skip it. For a detailed chart, put the takeaway and any essential values in nearby text that everyone can read.

**Check your description.** Cover the illustration and read the surrounding text with the alternative text. Could you still answer “Where will the outline appear on my phone?”$article$),
    (5, 'Make a goal form usable', 5, $article$A visible label helps someone decide what to enter. Its `for` attribute must match the field's `id`. The field's `name` is the key sent when the form is submitted.

```html
<form method="get">
  <label for="goal">Learning goal</label>
  <input id="goal" name="goal" required>
  <button type="submit">Preview goal</button>
</form>
```

Open this example as a practice page. Submit an empty field, then enter “Learn CSS” and submit again. The browser first asks you to fill the required field, then includes the value in the page URL. This example previews the value. Saving it for a learner would require a service that accepts and stores it.$article$),
    (6, 'Decide which CSS rule wins', 4, $article$A course card may inherit text color from its parent while its heading has a color of its own. A declaration that applies directly to the heading takes precedence over an inherited color.

```css
.course { color: #344054; }
.course h2 { color: #214e46; }
.course h2 { color: #193d37; }
```

Both heading rules use the same selector. In this stylesheet, their specificity is equal, so the later color wins. The paragraph inside the card still inherits the parent's color.

**Inspect it.** Add a paragraph and heading inside an element with class `course`. Toggle the last rule off in the browser's Styles panel. Predict the heading and paragraph colors before checking the result.$article$),
    (7, 'Measure a card with the box model', 4, $article$A card needs space around its text and a boundary that fits inside the column. Padding separates content from its border. Margin creates space outside the border.

```css
.lesson-card {
  box-sizing: border-box;
  width: 280px;
  padding: 16px;
  border: 1px solid #aaa;
}
```

With `border-box`, 280 pixels includes both borders and both sides of padding. The content area is 246 pixels wide. With `content-box`, the outer width would be 314 pixels.

**Inspect it.** Change just the horizontal padding to 24 pixels. The outside should stay 280 pixels wide with `border-box`. Use the box model diagram in developer tools to check your arithmetic.$article$),
    (8, 'Arrange actions with Flexbox', 4, $article$Course actions need room for labels of different lengths. Put related controls in a flex container and allow a new line when the available space runs out.

```css
.actions {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 0.75rem;
}
```

In the default row direction, `align-items` controls vertical alignment. The gap applies between adjacent items and between rows. The browser keeps the document order when wrapping.

**Test the tight case.** Put “Continue lesson” and “View course outline” buttons in the container. Narrow the window, then enlarge the text. Both actions should remain reachable without overlapping.$article$),
    (9, 'Give the reader a responsive grid', 5, $article$Start with the order you want on a phone. Put the course outline first and the article next in the HTML. Introduce a second column only when both pieces have room.

```css
.reader { display: grid; gap: 1rem; }
@media (min-width: 48rem) {
  .reader { grid-template-columns: 14rem minmax(0, 1fr); }
}
.reader pre { overflow-x: auto; }
```

The first column holds the outline. The article takes the remaining width. The zero minimum lets its track shrink even when a code sample contains a long line.

**Check the breakpoint.** Drag the viewport slowly across 48rem. At a narrow width, a long code example should scroll inside its own box while the rest of the article fits the screen.$article$),
    (10, 'Keep keyboard focus visible', 4, $article$On a lesson page, someone using a keyboard needs to see which action will run when they press Enter. Native links and buttons already participate in tab order. Give them a focus indicator that stays visible against the surrounding background.

```css
:focus-visible {
  outline: 3px solid #174c96;
  outline-offset: 3px;
}
```

**Walk the page.** Without touching the mouse, tab from the outline to “Mark complete” and back with Shift+Tab. Check the order, the indicator, and the visible label at each stop. If a clickable text element is skipped, consider whether it should be a button or link.$article$),
    (11, 'Find a missing asset in developer tools', 4, $article$Suppose your page loads but a diagram is missing. Start with the specific image request. A 404 tells you the server could not find the requested address. Compare the full request URL with the file's actual location, including letter case.

On a page at `/lessons/intro.html`, `src="chart.png"` points to `/lessons/chart.png`. If the file lives at `/images/chart.png`, the original path goes to a different directory.

**Reproduce and repair.** Point a local image at a misspelled filename, reload, and inspect the failed request. Fix the path and confirm that both the request and the rendered image recover.$article$),
    (12, 'Build and review a lesson page', 8, $article$Create a small course reader using the pieces you've practiced. Write one paragraph that teaches something, include an exercise, and link to the exercise from an outline. Give the page a meaningful browser title. Use the grid from the responsive layout lesson to place the outline beside the article on a wide screen.

**Review it like a learner.**

1. Open the page at phone width. Read the article without panning sideways.
2. Use only the keyboard to jump to the exercise. Check that the destination heading describes the task.
3. Disable the stylesheet. Read the headings, links and article in document order.

Fix one problem you observe, then repeat the exact check that exposed it.$article$)
  ) AS lesson(position, title, duration_minutes, body)
  UNION ALL
  -- JavaScript Essentials
  SELECT '384ee0b8-3c5f-430f-8b9f-16501b2e8a0c'::uuid, lesson.* FROM (VALUES
    (1, 'Store the facts of an enrollment', 3, $article$Model a course with the smallest values you need. A title is text, a lesson count is a number, and a yes-or-no answer can be a boolean. Use `const` for a binding that stays fixed and `let` for a value you plan to reassign.

```js
const title = 'Web Foundations'
const total = 12
let completed = 9
completed += 1
console.log(title, completed === total)
```

The last expression is false because ten of twelve lessons are complete. Try starting at eleven. Then try `'9'` in quotes and inspect the result of adding one. A value arriving from a text input needs conversion before arithmetic.$article$),
    (2, 'Calculate progress without losing precision', 4, $article$A percentage for display can be rounded. A threshold decision should use the underlying numbers. Ten completed lessons out of twelve is about 83.3 percent.

```js
const completed = 10
const total = 12
const label = Math.round(100 * completed / total) + '%'
const skillEarned = completed * 100 >= total * 80
```

The comparison includes exactly 80 percent. Rounding first can incorrectly promote a value just below a threshold. This calculation assumes a positive total.

**Check the boundary.** Test 7, 8 and 9 completed lessons out of 10. Write down the label and the earned flag for each before running your code.$article$),
    (3, 'Express a rule as a function', 4, $article$A coach wants the same inactivity rule everywhere. Put the comparison in a function with a name that tells the caller what the result means.

```js
function isAtRisk(inactiveDays) {
  return inactiveDays > 3
}

console.log(isAtRisk(3), isAtRisk(4))
```

The function takes a number of days and returns a boolean. It does not need to know where the number came from or what color the page uses. The two calls print false and true.

**Change the caller.** Print “Check in” or “On track” using the returned value. Keep the threshold in one place so every label agrees at the three-day boundary.$article$),
    (4, 'Group related fields in an object', 4, $article$An enrollment has several attributes that belong together. An object lets the caller name the field it needs. A copied object can represent a proposed change while keeping the previous values available.

```js
const previous = { course: 'SQL Fundamentals', completed: 4 }
const next = { ...previous, completed: previous.completed + 1 }
console.log(previous.completed, next.completed)
```

The spread copies the top-level fields. The later `completed` entry overrides the copied count. The two numbers printed are 4 and 5. Nested objects would still be shared unless copied separately.

**Try it.** Add a total lesson count to the original enrollment. Calculate the percentage from `next` and confirm that the original count stays at four.$article$),
    (5, 'Transform a roster with arrays', 4, $article$A roster is a collection. Use `filter` when you want fewer entries and `map` when you want a different representation of each entry.

```js
const roster = [
  { name: 'Aisha', daysAway: 2 },
  { name: 'Rohan', daysAway: 4 }
]
const names = roster
  .filter(student => student.daysAway > 3)
  .map(student => student.name)
```

The result contains only “Rohan”. The original objects are still available for the full roster. If nobody matches, the result is an empty array.

**Use the result.** Print a friendly message when `names.length` is zero. Test it by changing Rohan's count to three.$article$),
    (6, 'Check every prerequisite', 5, $article$A learner can start a course when every prerequisite course is complete. A set of completed course IDs makes each membership check explicit.

```js
const complete = new Set(['web'])
const canStart = ids => ids.every(id => complete.has(id))
console.log(canStart([]))
console.log(canStart(['web', 'js']))
```

The first call returns true because there is no prerequisite to block enrollment. The second returns false because JavaScript is missing. Using `some` would incorrectly allow enrollment after just one prerequisite.

**Test it.** Add `'js'` to the completed set and rerun the checks. An earned skill at 80 percent should never add a course to this set until every lesson is complete.$article$),
    (7, 'Count distinct days of activity', 4, $article$A learner may finish three lessons on Monday and one on Wednesday. To count active days, count calendar dates once each. Start with dates that have already been converted to the agreed reporting timezone and filtered to the seven-day window.

```js
const dates = ['2026-06-01', '2026-06-01', '2026-06-03']
const activeDays = new Set(dates).size
```

This returns two. Building the set from raw timestamps would usually count separate events on the same day.

**Check the model.** Add another Wednesday entry and then a Thursday entry. Only the Thursday entry should change the result. Think about which local date a late-night UTC event represents for a learner in another timezone.$article$),
    (8, 'Respond to a form submission', 5, $article$Listen to a form's submit event so the same behavior works for a button click and for Enter in a text field. This snippet expects a form containing a field named `goal` and a paragraph with the ID `feedback`.

```js
const form = document.querySelector('form')
form.addEventListener('submit', event => {
  event.preventDefault()
  const goal = new FormData(form).get('goal').trim()
  document.querySelector('#feedback').textContent =
    goal ? 'Selected goal: ' + goal : 'Enter a goal'
})
```

Using `textContent` inserts the value as plain text. Try spaces alone, then a goal containing angle brackets. Check that the first input produces guidance and the second appears exactly as typed.$article$),
    (9, 'Read a response asynchronously', 5, $article$A roster may arrive after the page is visible. An async function lets you express the steps in order while the browser remains responsive. Assume an example service returns a JSON list of courses.

```js
async function readCourses(url) {
  const response = await fetch(url)
  if (!response.ok) throw new Error('Courses could not be loaded')
  return response.json()
}
```

`fetch` can resolve even when the server returns a 404. Checking `ok` catches that case before parsing. A disconnected network can reject the promise earlier.

**Trace the result.** Sketch what the caller should display for an empty successful list, a successful list with one item, and a rejected call. Only the last case needs a retry action.$article$),
    (10, 'Restore a button after a failed save', 5, $article$While enrollment is pending, a disabled button helps the learner avoid submitting twice. Restore the control even if the request fails. Here `saveEnrollment` is the application's asynchronous save operation and `status` is a message element.

```js
async function submit(button, status, saveEnrollment) {
  button.disabled = true
  try {
    await saveEnrollment()
    status.textContent = 'Enrolled'
  } catch {
    status.textContent = 'Could not confirm enrollment. Refresh to check.'
  } finally {
    button.disabled = false
  }
}
```

**Exercise the failure path.** Pass an async function that throws. Check the message and the final button state. A network error can arrive after a server has saved the change, which is why the message leaves room to check.$article$),
    (11, 'Share a rule with a module', 4, $article$Keep a calculation independent from the page that displays it. A named export makes the rule available to other files while local variables stay inside the module.

```js
// progress.js
export function percent(done, total) {
  return Math.round(done * 100 / total)
}
```

```js
// page.js
import { percent } from './progress.js'
console.log(percent(3, 12) + '%')
```

Load `page.js` from a page with `<script type="module">` using a local development server. The import path is relative to the importing file. This example expects a positive total.

**Check it.** Reuse the export to format a second enrollment. Changing the display rounding in one module should affect both labels.$article$),
    (12, 'Recommend an eligible course', 7, $article$Build a small recommendation function. Each candidate has a title, a list of prerequisite IDs and a list of skill IDs. The caller supplies courses the learner has not enrolled in. Goals and completed course IDs are sets.

```js
function recommend(courses, goals, complete) {
  const eligible = courses.filter(c =>
    c.prerequisites.every(id => complete.has(id)))
  const score = c => c.skills.filter(id => goals.has(id)).length
  return eligible.sort((a, b) =>
    score(b) - score(a) || a.title.localeCompare(b.title))[0] ?? null
}
```

**Trace three candidates.** Use React with an unfinished prerequisite, SQL with a matching goal, and Research with no match. SQL should win. Remove the SQL goal and see how the title breaks the tie. Finally, block every course and check for `null` before displaying a title.$article$)
  ) AS lesson(position, title, duration_minutes, body)
  UNION ALL
  -- React Basics
  SELECT '28c890ed-9746-4ea1-8c7e-846303fc113c'::uuid, lesson.* FROM (VALUES
    (1, 'Turn a course summary into a component', 4, $article$A component describes a piece of the screen. Start with one that always renders the same course. React calls the function to obtain JSX, a description of the elements to show.

```jsx
export default function CourseSummary() {
  return (
    <article>
      <h2>React Basics</h2>
      <p>4 of 16 lessons complete</p>
    </article>
  )
}
```

Import it into your Vite app and render `<CourseSummary />`. A component name begins with an uppercase letter so JSX can distinguish it from built-in elements such as `article`.

**Inspect the output.** In the browser's Elements panel find the heading and paragraph. The component groups them in your code, while the browser receives ordinary HTML elements.$article$),
    (2, 'Put JavaScript expressions in JSX', 3, $article$Curly braces let a JSX element include values computed at render time. Keep the calculation close to the display if it is small and easy to name.

```jsx
function ProgressText() {
  const done = 4
  const total = 16
  const percent = Math.round(done * 100 / total)
  return <p className="progress">{done} of {total} lessons · {percent}%</p>
}
```

Change `done` to eight and the sentence becomes “8 of 16 lessons · 50%”. `className` connects the paragraph to a CSS class.

**Try a variation.** Add the number of remaining lessons to the sentence using `total - done`. Keep the calculation inside braces and the word “remaining” as ordinary text.$article$),
    (3, 'Pass course data through props', 4, $article$Two course cards can share their structure while displaying different facts. Pass the differences as props. The receiving component can destructure the object in its parameter list.

```jsx
function CourseCard({ title, completed, total }) {
  return <article><h2>{title}</h2><p>{completed}/{total} lessons</p></article>
}

function MyCourses() {
  return <CourseCard title="SQL Fundamentals" completed={3} total={10} />
}
```

The quoted title is text. The braces around the counts pass numbers, which matters when doing arithmetic. Treat props as the input for this render.

**Add another card.** Render both inside a section and pass the second one different counts. A change to the shared markup should appear on both cards.$article$),
    (4, 'Render an outline with stable keys', 4, $article$A lesson outline has one row for each lesson. Map the data to elements and give each sibling a key that identifies the same lesson across renders.

```jsx
function Outline({ lessons }) {
  return <ol>{lessons.map(lesson =>
    <li key={lesson.id}>{lesson.title}</li>
  )}</ol>
}
```

Here the example data has a stable lesson ID. A numbered position also works within one course when the position is its permanent identity. A title that an admin can edit makes a poor key.

**Reorder the data.** Add a lesson to the start. Which existing rows would receive new keys if you used their array indices? Which would keep their keys with IDs?$article$),
    (5, 'Choose what an empty course list says', 4, $article$Distinguish a learner with zero enrollments from one whose courses are still loading. If the request has finished successfully, the list component can use an early return for the empty case.

```jsx
function Courses({ courses }) {
  if (courses.length === 0) {
    return <p>No courses yet. Choose a goal to get a recommendation.</p>
  }
  return <ul>{courses.map(c => <li key={c.id}>{c.title}</li>)}</ul>
}
```

**Compare two renders.** Pass an empty array, then an array with one course. Inspect the text on each screen. The parent should handle a pending request before rendering this component so learners don't briefly see the empty message on every visit.$article$),
    (6, 'Open the outline with state', 4, $article$A normal local variable resets when a component renders again. State lets an interaction change the next render. Import `useState` from React and keep the open flag inside the component that owns the toggle.

```jsx
function OutlineToggle() {
  const [open, setOpen] = useState(false)
  return <>
    <button aria-expanded={open} onClick={() => setOpen(v => !v)}>
      Course outline
    </button>
    {open && <p>1. Your first component</p>}
  </>
}
```

The updater receives the previous value and returns its opposite. The expanded state and visible text now agree because both use the same flag. Activate the button twice with the keyboard and check each transition.$article$),
    (7, 'Send a lesson selection to the parent', 4, $article$A row knows which lesson it represents. The reader knows what should happen after a selection. Pass the behavior down as a callback and let the row call it with its own ID.

```jsx
function LessonRow({ lesson, onSelect }) {
  return <button onClick={() => onSelect(lesson.id)}>
    {lesson.title}
  </button>
}
```

Pass `onSelect={setSelectedId}` from a parent that holds the selected ID in state. The arrow function waits for a click. Calling `onSelect(lesson.id)` directly inside the prop expression would run during render.

**Trace a click.** Start with two rows. Select the second and display the parent's selected ID beside the outline. Only the clicked row's ID should appear.$article$),
    (8, 'Control a goal search field', 4, $article$A controlled input takes its current value from state and updates that state on every edit. Filter the options using the current query each time the component renders.

```jsx
function GoalSearch({ goals }) {
  const [query, setQuery] = useState('')
  const matches = goals.filter(g =>
    g.toLowerCase().includes(query.trim().toLowerCase()))
  return <>
    <label>Find a goal <input value={query}
      onChange={e => setQuery(e.target.value)} /></label>
    <ul>{matches.map(g => <li key={g}>{g}</li>)}</ul>
  </>
}
```

Import `useState` and pass an array of unique goal names. Type “SQ”, then clear the field. A blank query matches every name. Add a short message for a search with no matches.$article$),
    (9, 'Update a collection without mutating it', 4, $article$Completing a lesson should add its position once. Returning a new array makes the changed value visible to React and leaves earlier renders' snapshots intact.

```jsx
const [completed, setCompleted] = useState([1, 2])

function markComplete(position) {
  setCompleted(previous => previous.includes(position)
    ? previous
    : [...previous, position])
}
```

Place this code inside a component. With `[1, 2]` as the starting state, completing lesson three twice still leaves three entries. Directly pushing into the existing array can leave React with the same reference.

**Check the UI.** Render `completed.length` beside two practice buttons for lessons two and three. Predict the count after each click, including repeated clicks.$article$),
    (10, 'Keep the selected lesson in one place', 4, $article$An outline highlights the current lesson, and an article displays its body. Put the selected ID in their closest shared parent. Both children then receive values from the same render.

```jsx
function Reader({ lessons }) {
  const [id, setId] = useState(null)
  const current = lessons.find(l => l.id === id) ?? lessons[0]
  if (!current) return <p>No lessons yet.</p>
  return <>
    <OutlineNav lessons={lessons} currentId={current.id} onSelect={setId} />
    <article><h2>{current.title}</h2><p>{current.summary}</p></article>
  </>
}
```

Implement `OutlineNav` using the row callback from the selection lesson. Mark the current button with `aria-current="step"`. Select a different lesson and check that the highlight and article title change together.$article$),
    (11, 'Derive a percentage during render', 3, $article$A reader already has the lesson count and completed positions. Storing a separate percentage creates another value that can fall behind after a completion. Derive the label from the current props during render.

```jsx
function Progress({ done, total }) {
  if (total === 0) return <p>No lessons yet.</p>
  const percent = Math.round(100 * done / total)
  return <p>{done} of {total} complete ({percent}%)</p>
}
```

**Check two cases.** Render three of twelve, then zero of zero. The first case gives the learner both the count and 25 percent. The second has its own message because an empty course has no meaningful completion fraction.$article$),
    (12, 'Synchronize the browser tab title', 4, $article$Rendering updates the component tree. Use an effect when the selected lesson must also update a system outside that tree, such as the browser tab title.

```jsx
useEffect(() => {
  const previous = document.title
  document.title = lessonTitle + ' · Upskill'
  return () => { document.title = previous }
}, [lessonTitle])
```

Import `useEffect` and place the call at the top level of your reader component. When the dependency changes, React runs the previous cleanup and then applies the new title. Cleanup also runs when the reader leaves the page.

**Test it.** Switch lessons, then close the reader. Check the browser tab after each action, including the return to the original page.$article$),
    (13, 'Handle requests that finish out of order', 6, $article$Imagine selecting course B while course A is still loading. If A finishes last, its response must not replace B's lesson list. Give each effect run its own flag and ignore results after cleanup.

```jsx
useEffect(() => {
  let active = true
  setView({ status: 'loading' })
  loadLessons(courseId).then(
    lessons => { if (active) setView({ status: 'ready', lessons }) },
    () => { if (active) setView({ status: 'error' }) }
  )
  return () => { active = false }
}, [courseId])
```

This example assumes `loadLessons` is an imported, stable function that returns a promise. Render the ready, loading and error branches separately. Delay A in a practice loader, switch to B, and confirm B stays on screen when A finally resolves.$article$),
    (14, 'Reset an editor when its lesson changes', 4, $article$A title editor often starts with a saved title and then keeps an unsaved draft in state. Changing the title prop alone does not reinitialize that draft. If switching lessons should discard it, give each lesson's editor its own identity.

```jsx
<TitleEditor key={lesson.id} initialTitle={lesson.title} />
```

Inside `TitleEditor`, initialize `useState(initialTitle)`. React preserves this state while the key stays the same. Selecting a different lesson mounts a fresh editor.

**Test the choice.** Type an unsaved change in lesson one and switch to lesson two. Confirm that lesson two starts with its own title. If drafts must survive switching, store them by lesson ID in the parent instead.$article$),
    (15, 'Announce the result of a save', 4, $article$A learner who activates Save needs confirmation even if focus remains on the same button. Keep a status region mounted before placing the message inside it.

```jsx
<button disabled={saving} onClick={handleSave}>
  {saving ? 'Saving…' : 'Save goal'}
</button>
<p role="status">{message}</p>
```

In the handler, clear the old message, await the save, and then set the success text. On failure, keep the draft intact and explain how to retry. Restore the button when the attempt finishes.

**Review the interaction.** Use a slow practice save. Check that the button prevents another submission while pending, the status appears after confirmation, and the learner can retry after failure.$article$),
    (16, 'Assemble a two-lesson reader', 8, $article$Build a reader with two practice lessons and an outline. Each lesson needs a stable ID, title and short summary. Store the selected ID and completed IDs in the parent. Use those values to render the current article, selected outline row, and completion count.

**Acceptance walkthrough**

1. Open the reader and check that the first title agrees with the highlighted row.
2. Select lesson two and mark it complete twice. The count should stay at one of two.
3. Return to lesson one. Its summary should appear and lesson two should keep its completion mark.
4. Pass an empty list. Show a readable empty state without trying to access the first lesson.

When a check fails, identify which component owns the relevant value before changing the code.$article$)
  ) AS lesson(position, title, duration_minutes, body)
  UNION ALL
  -- SQL Fundamentals
  SELECT 'e63ce10d-cf9a-4bcd-8d17-62542aa335a1'::uuid, lesson.* FROM (VALUES
    (1, 'Identify what one row represents', 4, $article$Before writing a query, finish the sentence “One row represents …”. In `courses` it represents one course. In `enrollments` it represents one learner taking one course. Mixing those grains changes what a count means.

```sql
SELECT student_id, course_id, completed_lessons
FROM public.enrollments;
```

A student ID can appear several times. A course ID can also appear several times. The pair identifies the enrollment.

**Reason it out.** If a learner enrolls in two courses, how many new enrollment rows do you expect? How many new course rows? Keeping the course title with the course record lets an editor rename it once for every learner.$article$),
    (2, 'Select and sort a reproducible result', 4, $article$Use `SELECT` to choose columns and `ORDER BY` to define the sequence. Without an explicit ordering, PostgreSQL may return the same rows in a different order on the next run.

```sql
SELECT title, total_lessons
FROM public.courses
ORDER BY total_lessons DESC, title, id
LIMIT 3;
```

This finds three courses with the most lesson slots. The title breaks ties in length, and the unique ID breaks ties between identical titles. `LIMIT` applies after the ordering.

**Predict a change.** If two courses have 12 lessons and one has 16, which row must come first? Reverse the first sort direction and inspect which courses appear.$article$),
    (3, 'Filter rows and handle missing values', 4, $article$A missing value in SQL is `NULL`. An unlinked learner can have a student record before an authentication user is assigned. Ask explicitly whether the link is missing.

```sql
SELECT id, name
FROM public.students
WHERE user_id IS NULL
ORDER BY name, id;
```

The expression `user_id = NULL` produces an unknown result. A `WHERE` clause keeps rows only when its condition evaluates to true. An empty result from this query means every visible learner has a link.

**Try another filter.** Change it to `IS NOT NULL`. Under the same database snapshot and permissions, the counts from the two queries should add up to the number of visible students.$article$),
    (4, 'Join enrollments to readable names', 5, $article$Enrollment records use identifiers so that course titles and learner names can change independently. Join the identifiers to their parent tables when building a report.

```sql
SELECT s.name, c.title, e.completed_lessons
FROM public.enrollments AS e
JOIN public.students AS s ON s.id = e.student_id
JOIN public.courses AS c ON c.id = e.course_id
ORDER BY s.name, c.title;
```

The result still has one row per enrollment because each join matches one parent row. A learner with no enrollments has no row in this result.

**Trace a row.** Pick a course taken by two learners. Expect the same title on two rows, each with its own completion count. Adding the two counts would answer a different question from either learner's progress.$article$),
    (5, 'Include courses with zero enrollments', 5, $article$Start from the set you want to keep. To show every course, even before anyone enrolls, start with courses and left join enrollments.

```sql
SELECT c.title, count(e.student_id) AS learners
FROM public.courses AS c
LEFT JOIN public.enrollments AS e ON e.course_id = c.id
GROUP BY c.id, c.title
ORDER BY learners DESC, c.title;
```

A course with no match produces a row whose enrollment columns are null. `count(e.student_id)` skips that null and returns zero. `count(*)` would count the joined row and display one.

**Check by hand.** Sketch one course with two enrollments and another with none. Draw the three joined rows before grouping them. Compare the two ways of counting.$article$),
    (6, 'Calculate progress and a skill threshold', 4, $article$PostgreSQL divides two integers using integer division. To display progress, promote one operand to a decimal before dividing. For the 80 percent skill boundary, compare whole-number products directly.

```sql
SELECT c.title,
       round(100.0 * e.completed_lessons / c.total_lessons) AS percent,
       100 * e.completed_lessons >= 80 * c.total_lessons AS earns_skill
FROM public.enrollments AS e
JOIN public.courses AS c ON c.id = e.course_id;
```

Course totals here are positive. Eight of ten reaches the skill threshold, while a prerequisite requiring a finished course still needs ten of ten.

**Check the distinction.** Substitute nine of twelve and ten of twelve on paper. Which row earns the skill? Which is a completed prerequisite?$article$),
    (7, 'Count days inside a seven-day window', 6, $article$Define a reporting timezone before grouping timestamps by date. For a UTC report, translate activity to UTC, take its date, and include today and the six preceding dates.

```sql
WITH events AS (
  SELECT student_id, (occurred_at AT TIME ZONE 'UTC')::date AS day
  FROM public.learning_activity
)
SELECT student_id, count(DISTINCT day) AS active_days
FROM events
WHERE day BETWEEN (now() AT TIME ZONE 'UTC')::date - 6
              AND (now() AT TIME ZONE 'UTC')::date
GROUP BY student_id;
```

Two completions on one date contribute one active day. Learners without a qualifying event have no row in this aggregate. To include them, left join the result to students and use `coalesce(active_days, 0)`.

**Test a boundary.** Place one event just before midnight UTC and another just after. They belong to different reporting dates.$article$),
    (8, 'Find courses with no unmet prerequisite', 6, $article$A course is eligible when you cannot find a prerequisite that the learner still needs to finish. A nested `NOT EXISTS` expresses both checks. In the parameterized query below, `$1` is the learner's UUID.

```sql
SELECT c.title
FROM public.courses AS c
WHERE NOT EXISTS (
  SELECT 1 FROM public.course_prerequisites AS p
  WHERE p.course_id = c.id AND NOT EXISTS (
    SELECT 1 FROM public.enrollments AS e
    JOIN public.courses AS required ON required.id = e.course_id
    WHERE e.student_id = $1 AND e.course_id = p.prerequisite_id
      AND e.completed_lessons = required.total_lessons
  )
);
```

Read from the inside out. The inner query looks for proof of completion. Any prerequisite lacking that proof excludes the candidate. A course with no prerequisites passes automatically.

**Extend it.** Add a separate exclusion for already-enrolled courses when building a list of possible new enrollments.$article$),
    (9, 'Keep related changes in one transaction', 5, $article$Saving lesson progress can affect a completion row, an enrollment count and an activity record. If one write fails, earlier writes should roll back. Explore that behavior with a temporary table in a scratch SQL session.

```sql
CREATE TEMP TABLE practice_progress (position integer PRIMARY KEY);
BEGIN;
INSERT INTO practice_progress VALUES (1);
ROLLBACK;
SELECT count(*) FROM practice_progress;
```

The result is zero. Repeat the transaction with `COMMIT` in place of `ROLLBACK` and the count becomes one. The primary key also rejects a duplicate position.

**Apply the idea.** If a learner retries a completion, only a newly inserted completion should trigger an increment. Decide which result the application must check before updating the enrollment.$article$),
    (10, 'Check a center report against its inputs', 6, $article$A center has many learners and many coaches. Joining both child tables directly creates combinations of people. Two learners and three coaches produce six rows. Count each group at its own grain before combining the totals.

```sql
SELECT c.name,
  (SELECT count(*) FROM public.students s
   WHERE s.center_id = c.id) AS students,
  (SELECT count(*) FROM public.coaches k
   WHERE k.center_id = c.id) AS coaches
FROM public.centers c
ORDER BY c.name;
```

Each subquery returns one count, including zero for an empty group. The counts reflect the rows visible to the caller.

**Audit the result.** For one center, list the matching student rows and compare their number with the report. Then check an empty center. Both checks should work from the same query.$article$)
  ) AS lesson(position, title, duration_minutes, body)
  UNION ALL
  -- Building Dashboards
  SELECT 'f08811ff-d764-4b27-b036-78973978275a'::uuid, lesson.* FROM (VALUES
    (1, 'Start with a coach''s decision', 4, $article$At the start of a shift a coach has ten minutes for check-ins. A chart of total lessons completed across the organization does little to tell them whom to contact. A short list of learners with inactive courses gives them names, context and a next step.

Write the decision as a sentence. “I need to choose which learner in my center to contact today.” For each proposed field, ask what the coach might do differently after seeing it. A course title, last activity and progress can all change the conversation.

**Sketch the first screen.** Give the coach room for just three columns. Choose them and explain which decision each supports.$article$),
    (2, 'Define what at risk counts', 5, $article$Suppose Aisha has two inactive courses and Rohan has one. “At-risk courses” equals three. “Learners needing a check-in” equals two. Both numbers are correct, but the coach can only schedule two distinct conversations.

Write down the population, the unit being counted, and the rule before choosing the label. For a queue of active enrollments, one defensible definition is distinct learners in the coach's center with at least one unfinished course inactive for more than three days. For a learner who has just enrolled, the enrollment time gives you a starting point before the first activity.

**Check the edge.** Put one course exactly at three days and another just beyond. Write the expected label for each and keep those cases with the metric definition.$article$),
    (3, 'Separate current state from activity', 4, $article$An enrollment records the current completed lesson count. An activity row records that something happened at a particular time. Two learners may both be at 50 percent while only one studied yesterday.

For a current progress bar, read completed and total lessons. For a seven-day activity display, use dated events. Reconstructing a historical chart from today's percentage would make an old enrollment look as if it always had its current value.

**Choose the source.** For each question, identify the table and the minimum columns you need. “How far through SQL is Rohan?” “On which dates did Rohan study?” “When did Rohan enroll?” Check which answers would still be available if activity history were missing.$article$),
    (4, 'Build a roster without multiplying rows', 5, $article$Joining enrollments and raw activity by learner can inflate totals. Three enrollments joined to four events produce twelve rows for a single learner. Aggregate one side to the grain you need before joining.

```sql
WITH course_counts AS (
  SELECT student_id, count(*) AS courses
  FROM public.enrollments GROUP BY student_id
)
SELECT s.name, coalesce(cc.courses, 0) AS courses
FROM public.students s
LEFT JOIN course_counts cc ON cc.student_id = s.id;
```

The aggregate now has at most one row per student. The left join keeps learners who have never enrolled.

**Extend the sketch.** Add recent activity as a second aggregate with one row per learner. Before writing the join, state the maximum number of matches each learner can have on either side.$article$),
    (5, 'Choose a display for a specific comparison', 4, $article$A coach comparing 25, 50 and 75 percent completion can read three horizontal bars against a common baseline. A coach deciding whether to contact one learner may just need the exact fraction and a last-active date. Match the display to the comparison.

Use a fixed 0–100 percent scale for course progress. If a card rescales every bar relative to the fastest learner, the longest bar can look complete even when it represents 60 percent. A label such as “6 of 10 lessons” also explains how much work remains.

**Draw both views.** Sketch three bars for a roster and one detailed card for a learner. Put an exact value on each. Check whether a reader can identify a finished course without consulting a legend.$article$),
    (6, 'Design the seven-day activity display', 5, $article$“Active on 3 of the past 7 days” tells the reader both the measured unit and the window. A seven-cell strip can show whether those days were clustered or spread out. Use dates in chronological order and define which reporting timezone determines midnight.

Imagine events on Monday morning, Monday evening and Wednesday afternoon. A window containing both dates should fill two cells. A text equivalent could say “Active Monday and Wednesday”. If the event request fails, show that the data could not be loaded. Seven empty cells would imply a successful measurement of zero activity.

**Test the week.** Put the oldest event six dates before today. Move it back one date and check that the visible count falls by one.$article$),
    (7, 'Turn inactive courses into a check-in queue', 5, $article$A coach with seven learners needing attention wants a workable order. Start with learners who meet the inactivity rule. Within that group, one reasonable default is longest inactivity first. Use a stable secondary order for ties so the queue stays readable after refresh.

Give each row an explanation such as “SQL Fundamentals · last activity 6 days ago”. A learner with several inactive courses can have one row with a count and a detail view. That keeps one person from occupying several places in the outreach queue.

**Walk a sample.** Place learners inactive for two, four and six days into the queue. Select the first learner and write an opening question using only the evidence in the row.$article$),
    (8, 'Preserve context in a detail view', 4, $article$A summary should lead to the evidence behind it. If the roster says “1 course at risk”, opening that learner should reveal which course triggered the flag, its latest activity, and the current progress. Carry the learner ID into the detail request so people with similar names stay distinct.

When the coach goes back, preserve the filter and selected center context. Otherwise every check-in begins with finding the same place in the roster again.

**Paper test.** Sketch a filtered roster, a learner detail screen, and the roster after returning. Trace one at-risk count to a named course. Ask someone to point to the evidence for the flag without explaining the design first.$article$),
    (9, 'Distinguish no results from a failed load', 4, $article$Four screens can occupy the same space. A loading state says the request is pending. A populated state shows rows. An empty success says the request finished and matched no learners. An error says the app could not determine the answer.

For an at-risk filter, “No learners currently need a check-in” makes sense only after a successful response. A filtered search may need a different message, such as “No learners match this name” with a clear-search action. A failed request needs a retry that keeps the current filter.

**Write the messages.** Draft all four states for a center with a coach but no learners. Decide when you actually know the center is empty.$article$),
    (10, 'Keep the roster readable on a phone', 4, $article$On a narrow screen, place the learner name, risk reason and main action first. Secondary information can move to the detail view. A label such as “4 days since last activity” remains meaningful when the column header from a desktop table disappears.

Test a long course title, large text and a learner with no activity. Status needs a readable word as well as any color or icon. If a row opens a detail view, give it a focusable link or button with an accessible name.

**Try a check-in.** Using a narrow viewport, find the learner with the longest inactivity, open their course details, and return. Record the first point where you had to pan sideways, guess a label or repeat a search.$article$),
    (11, 'Explain why one course comes next', 5, $article$A recommendation has two jobs. The course must be available to take, and the learner should understand why it was selected. Filter out already-enrolled courses and unmet prerequisites before ranking goal matches. A strong goal match cannot make an unavailable course eligible.

For a learner with a React goal, completing Web Foundations can open JavaScript Essentials while React Basics still requires JavaScript completion. A reason such as “Completing JavaScript unlocks React Basics” is appropriate if your ranking actually follows that prerequisite path. For a direct match, name the shared skill.

**Check the copy.** Draft reasons for a direct match, a prerequisite step and a tie. Underline each claim and identify the data needed to support it.$article$),
    (12, 'Reconcile the dashboard before sharing it', 7, $article$Use a tiny roster with outcomes you can calculate by hand. Put two learners in one center and one in another. Give the first learner two inactive courses, the second a recently active course, and the third an inactive course. The first center's check-in queue should contain one learner.

Then move the first learner to the other center. Refresh each center's view. Their course progress should travel with them and the former coach's queue should drop to zero. Perform a transfer exercise with test records.

**Review the result.** Compare the summary count, visible roster and detail evidence. Check the three-day boundary and the empty state. Write down one discrepancy you found or one hand-calculated case the dashboard passed.$article$)
  ) AS lesson(position, title, duration_minutes, body)
  UNION ALL
  -- User Research 101
  SELECT 'cc0aa619-28ba-4b7f-99e6-44fcb0c6e7e6'::uuid, lesson.* FROM (VALUES
    (1, 'Turn a product idea into a research question', 4, $article$“Build a reminder button” proposes a solution before you know where the learner gets stuck. A research question should leave room for several explanations. Try “What happens between a learner's last session and their attempt to resume?”

Pick a decision the research can inform. If learners forget their place, a resume link may help. If the next lesson assumes knowledge they lack, a reminder may simply bring them back to the same obstacle.

**Rewrite a request.** Start with “Coaches need more charts.” Name the decision the coach makes, one thing you do not yet know about that decision, and one recent experience you could ask a coach to describe.$article$),
    (2, 'Find participants who experienced the problem', 4, $article$For a study about returning to learning, recruit people who recently tried to resume a course. Include someone who resumed easily and someone who stopped. Recruiting only frequent completers can hide obstacles that cause other learners to leave.

A short screening question might ask “When did you last open a course after a break?” Follow up with what happened, rather than asking whether they consider themselves motivated. For a coach workflow, recruit coaches who actually perform check-ins.

**Plan a small sample.** List three experiences you want represented and a way to reach each group. Record a gap you expect to remain. A handful of interviews can expose mechanisms, but cannot reliably estimate how common they are across the organization.$article$),
    (3, 'Prepare a short interview guide', 5, $article$Use a guide to cover the same topic across interviews without forcing the same answer. Open with a concrete event, follow its sequence, then ask about the outcome.

For a learner returning to a course, try these prompts:

1. “Tell me about the last time you came back to a course after a break.”
2. “What did you look for first?”
3. “What happened after that?”
4. “How did you decide you were in the right place?”

Keep a little time for unexpected details. Asking “Was the progress bar confusing?” names a cause the participant may never have considered.

**Practice.** Replace that leading question with a request to describe what the learner noticed on screen.$article$),
    (4, 'Capture what happened during a session', 4, $article$Before taking notes, explain the purpose of the session and who will see the findings. Ask permission separately for any recording. A participant should be able to continue without a recording or stop the session.

Separate observation from interpretation in your notes. “Opened the outline, scrolled to lesson four, then reopened lesson three” describes actions. “Unsure where to resume” is a possible interpretation. Preserve the difference so another researcher can consider alternatives.

**Try it.** A learner pauses for twelve seconds above the completion button. Write one observation and two plausible explanations. Then write a neutral follow-up, such as “What were you looking for at that point?”$article$),
    (5, 'Give a usability task a recognizable goal', 5, $article$A usability task describes what someone wants to achieve without naming the control you hope they will find. “Click the recommendation card” mostly tests whether the participant can follow your instruction.

Try this scenario with a practice learner account. “You finished Web Foundations and want to work toward React. Find a course you can start and tell me why you chose it.” Watch where the participant looks for the recommendation, how they interpret its reason, and whether they can enroll.

**Define success first.** Write down an observable end state, one point where you would offer help, and how you will record assisted completion. Keep assisted and independent outcomes distinct in your notes.$article$),
    (6, 'Follow up without suggesting an answer', 4, $article$When someone pauses, give them a moment. Asking “Is it the wording?” can turn your guess into their answer. Instead, invite them to describe what they expected and how the interface compared with that expectation.

Imagine a coach opens a learner row, returns to the roster, then opens the same row again. Ask “What were you hoping to find when you opened it the second time?” A reply about missing contact details points toward a different change from a reply about checking a course title.

**Practice with a partner.** Have one person describe a recent confusing interface. The listener may ask only about actions, expectations and outcomes. Write down the first explanation that surprised you.$article$),
    (7, 'Group observations into a defensible finding', 5, $article$After a session, put one observation on each note and keep a participant code with it. Group notes that describe the same difficulty. Repeated actions from one person can reveal a serious obstacle, but they still come from one participant.

Suppose P1 and P3 both opened the outline to locate their next unread lesson. P2 found it immediately from the progress card. A defensible finding is “Two participants used the outline to recover their place.” The contrasting case helps you investigate what cue P2 noticed.

**Check a cluster.** Write its common behavior, supporting participant codes, and one exception. Then write a question the cluster raises before proposing a design change.$article$),
    (8, 'Choose which finding to act on', 5, $article$A coach misreading a risk label could contact the wrong learner. A learner noticing inconsistent capitalization may still finish the task easily. Consider the consequence, whether the person can recover, and how much evidence you have for the explanation.

For each issue, describe the affected task and observed outcome. If one ambiguous label blocked a check-in, a small wording experiment may deserve attention even after one observation. Record the uncertainty and plan another check instead of assigning a precise score you cannot justify.

**Make a choice.** Compare a blocked enrollment with a slow but successful search. Choose one to address first, explain the trade-off, and identify evidence that could change your decision.$article$),
    (9, 'Prototype the smallest change worth testing', 5, $article$Suppose learners cannot tell which lesson comes after their last completed one. A paper outline with a clear “Continue lesson 4” action can test that idea before anyone changes the database. Include enough surrounding context to make the choice realistic.

Prepare a starting state with three completed lessons out of ten. Give each participant the same return-to-course scenario. Observe the first action, the destination, and whether they can explain why it is the right lesson. Avoid demonstrating the control first.

**Set a revision signal.** If participants choose the right lesson but think the button marks it complete, the placement may work while the label still needs revision. Write one such signal for your prototype.$article$),
    (10, 'Write a finding someone can act on', 6, $article$A short research note should let a teammate trace a recommendation back to a real observation. Include the decision, the task and participants, what happened, what you infer, and how you will test the proposed change.

**Example from a practice study.** Two of three returning learners reopened completed lessons while looking for the next one. Both checked the outline before starting. Try labeling the next unfinished lesson “Continue here” and repeat the task with new participants. This small sample does not establish the frequency of the problem across all learners.

**Write your note.** Use one finding from your interview or prototype exercise. Separate direct evidence from interpretation, omit identifying details, and end with the specific observation that would tell the team its revision helped.$article$)
  ) AS lesson(position, title, duration_minutes, body)
)
INSERT INTO public.course_lessons AS saved (course_id, position, title, duration_minutes, body)
SELECT a.course_id, a.position, a.title, a.duration_minutes, a.body
FROM articles a
JOIN public.courses c ON c.id = a.course_id AND a.position <= c.total_lessons
ON CONFLICT (course_id, position) DO UPDATE SET
  title = CASE WHEN saved.title ~ '[^[:space:]]' THEN saved.title ELSE excluded.title END,
  duration_minutes = coalesce(saved.duration_minutes, excluded.duration_minutes),
  body = CASE WHEN saved.body ~ '[^[:space:]]' THEN saved.body ELSE excluded.body END,
  revision = saved.revision + 1
WHERE saved.title !~ '[^[:space:]]' OR saved.body !~ '[^[:space:]]' OR saved.duration_minutes IS NULL;
