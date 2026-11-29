---
plugins: ["../../.."]
allowed_tools: [Read, Glob, Grep, Skill]
---
/discover:interview I plan to add a CSV export to our orders service, started from the admin page. The code is in another repository, so there is nothing to look up here.

We began this interview in a session that I lost. This was your first round:

❓ **Export scope**: Which orders does an export hold: every order, or the orders that the current filter of the admin page shows?

➡️ The orders that the current filter shows.

---

❓ **Row limit**: Is there a cap on the rows of one export, and what is it?

➡️ A cap of 50 000 rows, with a message that tells the user to narrow the filter.

---

❓ **Delivery**: Does the export download in the browser at once, or is it built in the background and sent as a link by email?

➡️ Built in the background, with the link sent by email.

---

❓ **Column set**: Does the file hold every column of an order, or the columns that the admin page shows?

➡️ The columns that the admin page shows.

My answers:

**Export scope**: the filtered orders, as you recommend.

**Delivery**: no, a direct download in the browser.

**Column set**: the columns that the admin page shows, as you recommend.

Go on with the interview from here.
