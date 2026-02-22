# מדריך התקנה ללקוח — Windows
# OpenClaw Secure Install Service

---

## מה תקבל

סוכן AI אוטונומי שרץ **מקומית על המחשב שלך** — גולש באינטרנט, קורא וכותב קבצים, מריץ פקודות, ומתחבר לפלטפורמות (WhatsApp, Telegram, Discord).

הכל מותקן עם **הגדרות אבטחה מחוזקות** — הסוכן לא יכול לגשת לסיסמאות, כרטיסי אשראי, או לשנות את עצמו.

---

## לפני שמתחילים — דרישות

### 1. Node.js 22+

פתח **PowerShell** (לחץ על Start → כתוב PowerShell → Enter) והריץ:

```powershell
node --version
```

אם מופיע `v22.x.x` או יותר — מצוין, עבור לשלב הבא.

אם לא מותקן או גרסה ישנה:
- הורד מ: https://nodejs.org/en/download
- בחר **Windows Installer (.msi)** — גרסה **22 LTS**
- התקן → Next → Next → Finish
- **סגור ופתח מחדש את PowerShell**

### 2. Docker Desktop (רק אם בוחרים מסלול Docker)

- הורד מ: https://www.docker.com/products/docker-desktop/
- התקן ופתח את Docker Desktop
- ודא שהאייקון של Docker (הלווייתן) מופיע בשורת המשימות למטה
- **חשוב:** אם Windows מבקש להפעיל WSL2 — אשר ובצע הפעלה מחדש

---

## בחר מסלול התקנה

| מסלול | מתאים ל... | רמת אבטחה |
|---|---|---|
| **A — Native** | רוב המשתמשים, פשוט ומהיר | גבוהה |
| **B — Docker** | מי שרוצה בידוד מקסימלי | גבוהה מאוד |

---

## מסלול A — התקנה רגילה (Native)

### שלב 1 — פתח PowerShell

Start → כתוב `PowerShell` → Enter

> **חשוב:** אל תלחץ "Run as Administrator". הסקריפט חייב לרוץ כמשתמש רגיל.

### שלב 2 — נווט לתיקייה

```powershell
cd "$HOME\Downloads\openclaw-installer"
```

> **הערה:** אם התיקייה במיקום אחר, החלף את הנתיב.
> אפשר לגרור את התיקייה לתוך PowerShell כדי לקבל את הנתיב.

### שלב 3 — אפשר הרצת סקריפטים (פעם אחת בלבד)

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

כשישאל — בחר **Y** (Yes).

### שלב 4 — הרץ את ההתקנה

```powershell
.\install-openclaw.ps1 -CustomerName "השם שלך"
```

> החלף `"השם שלך"` בשם האמיתי שלך.

ההתקנה עושה הכל אוטומטית:
- ✅ בודקת Node.js
- ✅ מתקינה OpenClaw
- ✅ מייצרת טוקן אבטחה
- ✅ כותבת קונפיגורציה מאובטחת
- ✅ נועלת הרשאות קבצים
- ✅ מריצה onboarding wizard
- ✅ מריצה בדיקת אבטחה

**ה-wizard ישאל:**
1. איזה מודל AI — בחר לפי מה שסיכמנו
2. מפתח API — הדבק את המפתח שקיבלת
3. ערוצים — WhatsApp/Telegram/Discord (אופציונלי)
4. Daemon — שירות רקע (בחר Yes)

### שלב 5 — אימות

```powershell
.\verify-install.ps1
```

צריך לראות: **כל הבדיקות PASS** (ירוק).

### סיום!

OpenClaw מותקן ומאובטח. הסוכן מוכן לשימוש.

---

## מסלול B — התקנת Docker (בידוד מקסימלי)

### שלב 1 — ודא ש-Docker Desktop רץ

לחץ על האייקון של Docker (🐳) בשורת המשימות למטה.
צריך לכתוב: **Docker Desktop is running**.

### שלב 2 — פתח PowerShell

Start → כתוב `PowerShell` → Enter

> **חשוב:** אל תלחץ "Run as Administrator".

### שלב 3 — נווט לתיקיית Docker

```powershell
cd "$HOME\Downloads\openclaw-installer\docker"
```

### שלב 4 — אפשר הרצת סקריפטים (פעם אחת בלבד)

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

כשישאל — בחר **Y** (Yes).

### שלב 5 — הרץ את ה-Deployment

```powershell
.\deploy-openclaw-docker.ps1 -CustomerName "השם שלך"
```

הסקריפט יבקש ממך **מפתח API** — הדבק את המפתח שקיבלת.

ההתקנה עושה הכל אוטומטית:
- ✅ בודקת Docker
- ✅ מכינה תיקיות (workspace, credentials, config)
- ✅ מייצרת טוקן אבטחה
- ✅ כותבת קונפיגורציה מאובטחת
- ✅ בונה Docker image
- ✅ מפעילה container מאובטח
- ✅ מריצה בדיקות אבטחה

> **בנייה ראשונה לוקחת 2-5 דקות** (תלוי במהירות האינטרנט).

### שלב 6 — אימות

```powershell
.\verify-docker-install.ps1
```

צריך לראות: **כל 17 הבדיקות PASS** (ירוק).

### פקודות שימושיות אחרי ההתקנה

```powershell
# לצפות ב-logs בזמן אמת:
docker compose logs -f

# לעצור את הסוכן:
docker compose down

# להפעיל מחדש:
docker compose restart

# לפתוח shell בתוך הסוכן:
docker exec -it openclaw sh

# סטטוס:
docker compose ps
```

---

## פתרון בעיות

### "node: command not found" או "'node' is not recognized"
Node.js לא מותקן או לא ב-PATH.
- הורד והתקן מ: https://nodejs.org/en/download
- **סגור ופתח מחדש את PowerShell** אחרי ההתקנה

### "'docker' is not recognized"
Docker Desktop לא מותקן. הורד מ:
https://www.docker.com/products/docker-desktop/

### "Cannot connect to the Docker daemon"
Docker Desktop לא רץ. פתח אותו מ-Start Menu.

### "running scripts is disabled on this system"
הריצ:
```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

### "gyp ERR!" או "Visual Studio"
זה נפתר אוטומטית — הסקריפט מזהה ומתקן בעצמו.

### "Do NOT run as Administrator"
סגור את PowerShell ופתח אותו **בלי** "Run as Administrator".

### "0 critical" לא מופיע בבדיקת האבטחה
הריצ:
```powershell
openclaw doctor --fix
```
ואז שוב:
```powershell
openclaw security audit --deep
```

---

## מה מותר ומה חסום

### מותר לסוכן:
- גישה לקבצי workspace
- גלישה באינטרנט
- הרצת git, npm, node, python
- חיפוש באינטרנט
- חיבור ל-WhatsApp, Telegram, Discord

### חסום:
- גישה לסיסמאות שמורות ב-Chrome/Edge/Firefox
- גישה לכרטיסי אשראי שמורים בדפדפן
- שינוי ההגדרות של עצמו
- הרצה עם הרשאות Administrator
- גישה ל-SSH keys
- גישה לקבצי מערכת (C:\Windows, C:\Program Files)

---

## תמיכה

נתקלת בבעיה? צור קשר:
- [כאן תוסיף את פרטי הקשר שלך]

---

*OpenClaw Secure Install Service*
