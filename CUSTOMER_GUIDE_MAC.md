# מדריך התקנה ללקוח — macOS
# OpenClaw Secure Install Service

---

## מה תקבל

סוכן AI אוטונומי שרץ **מקומית על המחשב שלך** — גולש באינטרנט, קורא וכותב קבצים, מריץ פקודות, ומתחבר לפלטפורמות (WhatsApp, Telegram, Discord).

הכל מותקן עם **הגדרות אבטחה מחוזקות** — הסוכן לא יכול לגשת לסיסמאות, כרטיסי אשראי, או לשנות את עצמו.

---

## לפני שמתחילים — דרישות

### 1. Node.js 22+

פתח **Terminal** (Cmd+Space → כתוב Terminal → Enter) והריץ:

```bash
node --version
```

אם מופיע `v22.x.x` או יותר — מצוין, עבור לשלב הבא.

אם לא מותקן או גרסה ישנה:

```bash
# אופציה א' — Homebrew (מומלץ):
brew install node@22

# אופציה ב' — אם אין Homebrew, התקן אותו קודם:
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew install node@22
```

### 2. Docker Desktop (רק אם בוחרים מסלול Docker)

- הורד מ: https://www.docker.com/products/docker-desktop/
- התקן ופתח את Docker Desktop
- ודא שהאייקון של Docker (הלווייתן) מופיע בשורת התפריטים למעלה

---

## בחר מסלול התקנה

| מסלול | מתאים ל... | רמת אבטחה |
|---|---|---|
| **A — Native** | רוב המשתמשים, פשוט ומהיר | גבוהה |
| **B — Docker** | מי שרוצה בידוד מקסימלי | גבוהה מאוד |

---

## מסלול A — התקנה רגילה (Native)

### שלב 1 — פתח Terminal

`Cmd + Space` → כתוב `Terminal` → Enter

### שלב 2 — נווט לתיקייה

```bash
cd ~/Downloads/openclaw-installer
```

> **הערה:** אם התיקייה במיקום אחר, החלף את הנתיב.
> אפשר גם לגרור את התיקייה לתוך Terminal כדי לקבל את הנתיב.

### שלב 3 — תן הרשאות הרצה

```bash
chmod +x install-openclaw.sh verify-install.sh
```

### שלב 4 — הרץ את ההתקנה

```bash
./install-openclaw.sh --customer "השם שלך"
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

```bash
./verify-install.sh
```

צריך לראות: **כל הבדיקות PASS** (ירוק).

### סיום!

OpenClaw מותקן ומאובטח. הסוכן מוכן לשימוש.

---

## מסלול B — התקנת Docker (בידוד מקסימלי)

### שלב 1 — ודא ש-Docker Desktop רץ

לחץ על האייקון של Docker (🐳) בשורת התפריטים למעלה.
צריך לכתוב: **Docker Desktop is running**.

### שלב 2 — פתח Terminal

`Cmd + Space` → כתוב `Terminal` → Enter

### שלב 3 — נווט לתיקיית Docker

```bash
cd ~/Downloads/openclaw-installer/docker
```

### שלב 4 — תן הרשאות הרצה

```bash
chmod +x deploy-openclaw-docker.sh verify-docker-install.sh entrypoint.sh
```

### שלב 5 — הרץ את ה-Deployment

```bash
./deploy-openclaw-docker.sh --customer "השם שלך"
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

```bash
./verify-docker-install.sh
```

צריך לראות: **כל 17 הבדיקות PASS** (ירוק).

### פקודות שימושיות אחרי ההתקנה

```bash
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

### "command not found: node"
Node.js לא מותקן. הריצ:
```bash
brew install node@22
```

### "command not found: docker"
Docker Desktop לא מותקן. הורד מ:
https://www.docker.com/products/docker-desktop/

### "Cannot connect to the Docker daemon"
Docker Desktop לא רץ. פתח אותו מ-Applications.

### "permission denied" בהרצת הסקריפט
תן הרשאות הרצה:
```bash
chmod +x *.sh
```

### "gyp ERR!" או "Visual Studio"
זה נפתר אוטומטית — הסקריפט מזהה ומתקן בעצמו.

### "0 critical" לא מופיע בבדיקת האבטחה
הריצ:
```bash
openclaw doctor --fix
```
ואז שוב:
```bash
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
- גישה לסיסמאות ולכרטיסי אשראי
- שינוי ההגדרות של עצמו
- הרצה עם הרשאות admin/root
- גישה ל-SSH keys
- גישה ל-Keychain של macOS

---

## תמיכה

נתקלת בבעיה? צור קשר:
- [כאן תוסיף את פרטי הקשר שלך]

---

*OpenClaw Secure Install Service — $(Get-Date -Format 'yyyy')*
