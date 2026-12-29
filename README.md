# Agency OS

Your agency's CRM: projects, editors, clients, leaderboard and finance in one page.

## For the team

- **Open it:** use the link your admin sends you (bookmark it, and add it to your phone's home screen if you like).
- **Editors:** pick the **Editor** tab and sign in with your name and the password your admin gave you. Change your password in **⚙ Settings** after your first sign-in.
  - On **My Projects**, click **Add min** to enter the minutes you edited. Minutes lock once the video is sent to the client (status *Client Review* or *Done*). Ask the admin if a number needs fixing.
  - The **Leaderboard** ranks editors by minutes of videos delivered to clients this month.
- **Clients:** pick the **Client** tab and sign in with your brand name and password.
- Changes save automatically.

## For the admin

- Sign in on the **Admin** tab. Change the admin password any time in **⚙ Settings**.
- **Add an editor:** ⚙ Settings → add them to a team or as an individual. A login box pops up with their starting password. Copy it and send it to them privately.
- **Add a client:** ⚙ Settings → client accounts.
- **Delete a row:** click the 🗑 at the end of the row. It goes to the **🗑 Bin** (top right) and can be restored for 45 days. You can delete any row.
- **Editors deleting rows:** every editor has **🗑 Delete** on rows they added themselves, until the video is sent to the client. On other rows of theirs (added by you, or already sent) they get **🚩 Ask to delete**. Their request appears at the top of your Editors board, where you choose **Delete row** or **Keep it**.
- **Added twice?** If someone adds a project with the same Drive link (any month) or the same name (same month) as one already on the board, they get a warning before it's saved, and both rows show **⚠ Added twice?**. Editors are only compared with their own projects; you see duplicates across everyone.
- **Reset someone's password:** ⚙ Settings → type a new one next to their name → Update. Passwords are stored scrambled, so the old one can't be shown.
- After 10 wrong passwords in a row, that login is paused for 15 minutes.

## Client rates, payments and invoices (admin only)

**Adding a client and their price.** On the **Clients** page, use **＋ Add a client** at the top. Type the name, choose **Per minute of video** (for example $3/min) or **A flat price per video** (for example $50), enter the rate in US $, then click **Add client**. No login is needed. Change a client's price any time under 🔒 **Charges** next to their name. A client with no price shows a ⚠ reminder. Only you can see prices.

**Client logins (optional).** Only if a client should see their own projects: ⚙ Settings → client accounts → name + password (8+ characters).

**Automatic amounts.** When a video goes to the client (status **Client Review** or **Done**), its amount is worked out automatically (the client's rate × the editor's minutes, or the flat price). It appears as **unpaid** for that client in **Invoices** and counts in Finance revenue. You don't type revenue yourself. If you do type a revenue by hand on a project, your number is kept.

**Client payments**, at the top of the Invoices tab:
- **Unpaid**, **Paid this month** and **Paid all time**, with a row per client. Open a client to see each video and mark it **✓ Paid**, or use **Mark all unpaid as paid**.
- Paid videos keep their amount even if you change the client's rate later.

**⚡ Create an invoice from recent work:** pick the client and **the last 7 days**, **14 days**, **month** or **all unpaid work**. The invoice is filled in with every unpaid video from that period, priced from the client's rate. Check it, then **Save**, **Download PDF** or **Email to client**. Marking that invoice paid marks its videos paid.

**Invoices**
- **📇 Saved client details:** company name, contact person, email, phone, address and tax ID are saved when you save an invoice, and fill in by themselves next time. Pick a client under **1. Bill to**, or add and edit details at the bottom of the Invoices page. Only you can see them.
- **⚠ Possible duplicate:** you're warned if the invoice number is already used, if the same client already has an invoice with the same date and total, if a video is already on another invoice, or if a line is on the invoice twice. **Save** and **Email** ask you to confirm first.
- **Your logo** is on every invoice automatically. To replace it everywhere, swap the files in `assets/`.
- **＋ New invoice** builds one by hand. **＋ Add unpaid finished projects** adds that client's unpaid videos.
- **⬇ Download PDF** saves it. **✉ Email to client** sends it once email sending is set up (see Technical notes). Until then it downloads the PDF and opens your own email app with the message written for you.

## 🧹 Fixing a money mistake (admin only)

Open **Finance** and click **🧹 Fix a money mistake** (below the chart). It lists every amount recorded for the month you're viewing (use ‹ › to switch months), each with its own button. Every button asks you to confirm first.

| Wrong amount | What to click |
|---|---|
| A project's revenue | **Remove amount** keeps the project with no price. **Use client's rate** recalculates it. **🗑 Delete project** moves the whole project to the 🗑 Bin. |
| Taka revenue or a profit override | **Remove** |
| An expense | **Remove** (goes to the Finance 🗑 Bin for 45 days) |
| An invoice | **Delete invoice** (its videos keep their paid/unpaid status) |
| A video marked paid by mistake | **Undo paid** puts it back to Unpaid |

On the **Editors** board you can also click a project's revenue and press **Remove**. Pay mistakes (minutes, rates, extras) are fixed in the **Work Log**. Deleted projects and expenses can be restored from the 🗑 Bins.

## Work Log (admin only)

**Editors (paid per project)**
- On the **Editors** board, set each project's **Client** while you assign the editor. Only admins see the Client column. Editors never receive client names at all.
- In **Work Log**, every project assigned that month is listed under its editor. Type the **minutes**, and the pay is worked out automatically.
- Set prices in the **💰 Editor prices** table: clients down the side, editors across the top, in **taka per minute**. For example, ৳200 for one editor and ৳160 for another on the same client. It saves by itself.
- **Usual price** is what an editor gets for any client you leave empty.
- Boxes that still need a price are yellow, and a note lists the projects counting as ৳0.
- To pay one project differently, type a price in that project's box. It wins over the table.
- A new price also changes the pay shown for earlier months. Use **⬇ Download month** first if you need to keep a month as it was.
- Add an **Extra** amount on any project that needs bonus pay, such as an advanced edit.

**Designers and scriptwriters**
- **Add them:** ⚙ Settings → **＋ Add a team member**. Type the name and choose **🖼️ Designer** or **✍️ Scriptwriter** (or **🎬 Video editor** plus a team). A starting password pops up; send it privately. To change someone's job later, use **Team Logins** in Settings.
- **They sign in on the Editor tab** and only see **My Work**. There they click **📤 Submit finished work**: what they made, how many, and the link to their files. No board, goals, clients or money. They can **Withdraw** it until you approve it.
- **You approve** at the top of the **Work Log** tab. An orange number on the tab shows how many are waiting. **✓ Approve** adds the work to the pay at your per-thumbnail or per-script rate; **↺ Needs changes** sends it back.
- You can still add extra thumbnail or script work by hand in the Work Log.

**Month-end**
- Use **‹ ›** to switch months. **⬇ Download month (Excel)** gives every editor project with minutes, rate, extra and pay, plus designer and writer totals.

## 🏆 Monthly Goals (editors and admin)

Three goals each month, with a bonus for everyone who hits them. Everyone can see how everyone is doing on the **🏆 Goals** tab.

| Goal | How to win |
|---|---|
| 🧊 **Clean Cut** | Fewer than 5 client feedbacks this month. Everyone starts with 5 ❤️ lives, and each feedback costs one. |
| ⏰ **Never Late** | Every deadline this month hit: the video is sent to the client (Client Review or Done) by the end of the deadline day. |
| 🔥 **Minute Machine** | The most minutes delivered this month. Ties share the 👑. |

- **Feedback is counted automatically.** A video that was in **Client Review** and goes back to work (anything except **Done**) counts as one client feedback. Admin can correct a count with **− / +** on the Clean Cut card.
- **To qualify for Clean Cut and Never Late,** an editor must deliver at least **3** videos that month, so an idle month doesn't win.
- **Admin sets the bonus amounts (in ৳)** and the rules under **⚙ Goal settings** at the bottom of the Goals page. Bonuses also appear in the **Work Log** and its Excel download.
- **The month is a calendar month** (the 1st to the last day). Results become final when the month ends.
- **Editors only see names, counts and minutes,** never project titles, clients or prices. Bonus amounts are shown, because they're the prize.

## Who sees what

| | Admin | Editor | Client |
|---|---|---|---|
| Project board | ✅ all | ✅ all projects (edits their own) | only their own projects |
| Minutes | ✅ edit | their own (locked once sent), and totals on the leaderboard | – |
| Which client a project is for | ✅ | – | their own |
| Client rates, revenue, unpaid/paid, invoices | ✅ | – | – |
| Finance, salaries, expenses, leads, Work Log pay | ✅ | – | – |
| Logins | ✅ | their own | their own |

These rules are enforced by the database, not just hidden on screen. Editors and clients never receive the hidden information at all, even through the browser's developer tools.

**Other protections**
- Editors see full details only for **their own** projects. For other editors' projects they get just the name, status and minutes the leaderboard needs: no titles, notes, links or dates.
- Passwords need at least 8 characters. They're scrambled and kept in a table no one can read, not even the admin's browser.
- Wrong passwords: 5 tries per browser every 15 minutes, and 20 per account from new browsers. A browser that has signed in to an account before is never locked out by other people's guessing.
- Admin logins last 7 days, others 30. Resetting someone's password or deleting their account signs them out everywhere at once.
- Anything editors or clients type is checked by the database (IDs, statuses, dates, minutes) and shown as plain text, so it can't run code on the admin's screen.
- The page loads its code only from this site (`vendor/`, with fingerprint checks), talks only to your own database, and can't be embedded by other websites. Email and phone sign-up are switched off in Supabase.

**What software can't stop:** an editor sees the footage they edit, so a logo or brand in the video itself is visible to them. Keep client names out of project titles, notes, file names and shared-folder names (use a code like "NW-014" instead).

## Technical notes

- `index.html`: the whole app, hosted free on GitHub Pages.
- `supabase/schema.sql`: database tables and access rules. You can run it again safely.
- `supabase/functions/ai-robot`: the AI robot. It only answers signed-in users. It needs an `OPENAI_API_KEY` secret in Supabase (Edge Functions → Secrets).
- `supabase/functions/send-invoice`: emails invoices with the PDF attached, using Resend (resend.com). To turn it on, add two secrets in Supabase (Edge Functions → Secrets): `RESEND_API_KEY`, and `INVOICE_FROM` (for example `Your Agency <invoices@youragency.com>`, on a domain you've verified in Resend).
- The Supabase URL and public key in `index.html` are meant to be public. The database rules keep the data safe.
