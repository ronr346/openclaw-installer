# מדריך התקנה מאובטחת של OpenClaw למחשבים פרטיים
# Windows + macOS

---

## מה זה OpenClaw?

OpenClaw הוא סוכן AI אוטונומי שרץ **מקומית** על המחשב שלך.
הוא יכול לגלוש באינטרנט, לקרוא ולכתוב קבצים, להריץ פקודות, ולהתחבר לפלטפורמות הודעות (WhatsApp, Telegram, Discord ועוד).

### למה צריך אבטחה?

- OpenClaw מקבל גישה רחבה למערכת — קבצים, טרמינל, רשת
- חוקרי אבטחה (CrowdStrike, Microsoft, Snyk) גילו skills זדוניים ב-ClawHub
- בלי הגדרות נכונות, הסוכן יכול לגשת לסיסמאות שמורות, כרטיסי אשראי, ומפתחות SSH

**המדריך הזה מבטיח שתקבל את מלוא היכולות בלי לסכן את המחשב.**

---

## דרישות מערכת

| רכיב | גרסה מינימלית |
|---|---|
| **Node.js** | 22+ |
| **npm** | 10+ |
| **Windows** | 10/11 |
| **macOS** | 14+ (Sonoma) |

---

## חלק א' — התקנה על Windows

### שלב 1 — בדיקת Node.js

פתח PowerShell או Git Bash:

```bash
node --version
```

אם אין Node.js או שהגרסה מתחת ל-22:

```bash
# הורדה מהאתר הרשמי:
# https://nodejs.org/en/download
# בחר גרסה 22 LTS ומעלה
```

### שלב 2 — התקנת OpenClaw

```bash
npm install -g openclaw@latest
```

> **אם מופיעה שגיאת Visual Studio / node-gyp:**
> זה קשור לחבילת Discord Opus. הפתרון:
> ```bash
> npm install -g --ignore-scripts openclaw@latest
> ```
> זה מדלג על קומפילציה של חבילות native. OpenClaw יעבוד מצוין — רק תמיכת קול ב-Discord לא תפעל.

### שלב 3 — אימות התקנה

```bash
openclaw --version
```

### שלב 4 — יצירת קונפיגורציה מאובטחת

צור את הקובץ `%USERPROFILE%\.openclaw\openclaw.json`:

```json5
{
  // Gateway — נעול ל-localhost בלבד עם טוקן אימות
  "gateway": {
    "mode": "local",
    "bind": "loopback",
    "auth": {
      "mode": "token",
      "token": "YOUR_RANDOM_TOKEN_HERE"
    },
    "trustedProxies": ["127.0.0.1"]
  },

  // כלים — הרשאות רחבות עם גבולות אבטחה
  "tools": {
    "fs": {
      "workspaceOnly": false
    },
    "exec": {
      "timeoutSec": 1800,
      "notifyOnExit": true
    },
    "web": {
      "search": { "enabled": true },
      "fetch": { "enabled": true }
    },
    "elevated": {
      "enabled": false,
      "allowFrom": {}
    },
    "deny": ["gateway"]
  },

  // סוכנים — גישת קריאה+כתיבה ל-workspace
  "agents": {
    "defaults": {
      "sandbox": {
        "workspaceAccess": "rw"
      }
    }
  },

  // Logging — צנזור מידע רגיש ב-logs
  "logging": {
    "redactSensitive": "tools"
  },

  // Discovery — חשיפה מינימלית ברשת
  "discovery": {
    "mdns": { "mode": "minimal" }
  }
}
```

#### יצירת טוקן אקראי

החלף את `YOUR_RANDOM_TOKEN_HERE` בטוקן שנוצר כך:

```bash
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

### שלב 5 — נעילת הרשאות

```powershell
# PowerShell — הגבלת גישה לתיקייה למשתמש בלבד
icacls "$env:USERPROFILE\.openclaw" /inheritance:r /grant:r "${env:USERNAME}:(OI)(CI)F"
```

### שלב 6 — Onboarding

```bash
openclaw onboard --install-daemon
```

ה-wizard ישאל על:
- **LLM** — איזה מודל להשתמש (Claude, GPT, Gemini)
- **מפתח API** — יישמר ב-`credentials/`
- **ערוצים** — WhatsApp, Telegram, Discord (אופציונלי)
- **Daemon** — שירות רקע

### שלב 7 — אימות אבטחה

```bash
openclaw doctor
openclaw security audit --deep
```

ודא שמופיע: `0 critical`

---

## חלק ב' — התקנה על macOS

### שלב 1 — התקנת Node.js 22+

```bash
# אופציה א' — Homebrew (מומלץ):
brew install node@22

# אופציה ב' — nvm:
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.0/install.sh | bash
nvm install 22
```

### שלב 2 — התקנת OpenClaw

```bash
npm install -g openclaw@latest
```

### שלב 3 — אימות התקנה

```bash
openclaw --version
```

### שלב 4 — יצירת קונפיגורציה מאובטחת

צור את הקובץ `~/.openclaw/openclaw.json`:

```json5
{
  // Gateway — נעול ל-localhost בלבד עם טוקן אימות
  "gateway": {
    "mode": "local",
    "bind": "loopback",
    "auth": {
      "mode": "token",
      "token": "YOUR_RANDOM_TOKEN_HERE"
    },
    "trustedProxies": ["127.0.0.1"]
  },

  // כלים — הרשאות רחבות עם גבולות אבטחה
  "tools": {
    "fs": {
      "workspaceOnly": false
    },
    "exec": {
      "timeoutSec": 1800,
      "notifyOnExit": true
    },
    "web": {
      "search": { "enabled": true },
      "fetch": { "enabled": true }
    },
    "elevated": {
      "enabled": false,
      "allowFrom": {}
    },
    "deny": ["gateway"]
  },

  // סוכנים — גישת קריאה+כתיבה ל-workspace
  "agents": {
    "defaults": {
      "sandbox": {
        "workspaceAccess": "rw"
      }
    }
  },

  // Logging — צנזור מידע רגיש ב-logs
  "logging": {
    "redactSensitive": "tools"
  },

  // Discovery — חשיפה מינימלית ברשת
  "discovery": {
    "mdns": { "mode": "minimal" }
  }
}
```

#### יצירת טוקן אקראי

```bash
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

### שלב 5 — נעילת הרשאות (חשוב!)

```bash
chmod 700 ~/.openclaw
chmod 600 ~/.openclaw/openclaw.json
chmod 700 ~/.openclaw/credentials
```

### שלב 6 — Onboarding

```bash
openclaw onboard --install-daemon
```

### שלב 7 — אימות אבטחה

```bash
openclaw doctor
openclaw security audit --deep
```

---

## חלק ג' — מה ההגדרות עושות (הסבר)

### gateway.bind: "loopback"

ה-Gateway הוא השרת של OpenClaw. `loopback` אומר שהוא מאזין **רק מהמחשב עצמו**.
אף אחד ברשת לא יכול להתחבר אליו.

> **לעולם אל תשנה ל-`"0.0.0.0"`** — זה חושף את הסוכן לכל הרשת.

### gateway.auth.token

כל חיבור ל-Gateway דורש טוקן. בלי זה כל תוכנה על המחשב יכולה לדבר עם הסוכן.

### tools.elevated: false

מונע מהסוכן להריץ פקודות עם הרשאות admin/root.
גם אם הסוכן "חושב" שהוא צריך sudo — הוא לא יוכל.

### tools.deny: ["gateway"]

הסוכן **לא יכול לשנות את הקונפיגורציה שלו**.
זה מונע מצב שבו skill זדוני מחליש את ההגנות.

### logging.redactSensitive: "tools"

מידע רגיש (API keys, tokens) מצונזר אוטומטית ב-logs.

### discovery.mdns.mode: "minimal"

מפחית את החשיפה של OpenClaw ברשת המקומית למינימום ההכרחי.

---

## חלק ד' — מידע רגיש שחייבים להגן עליו

### נתיבים שהסוכן לעולם לא צריך לגעת בהם:

#### Windows:
| נתיב | מה יש שם |
|---|---|
| `%LOCALAPPDATA%\Google\Chrome\User Data\` | סיסמאות, כרטיסי אשראי, cookies |
| `%LOCALAPPDATA%\Microsoft\Edge\User Data\` | סיסמאות, כרטיסי אשראי, cookies |
| `%APPDATA%\Mozilla\Firefox\` | פרופיל Firefox + סיסמאות |
| `%USERPROFILE%\.ssh\` | מפתחות SSH |
| `%USERPROFILE%\.gnupg\` | מפתחות GPG |
| `%USERPROFILE%\.openclaw\credentials\` | API tokens של OpenClaw |
| `%USERPROFILE%\.openclaw\openclaw.json` | הקונפיגורציה עצמה |
| `C:\Windows\` | קבצי מערכת |
| `C:\Program Files\` | תוכנות מערכת |

#### macOS:
| נתיב | מה יש שם |
|---|---|
| `~/Library/Application Support/Google/Chrome/` | סיסמאות, כרטיסי אשראי, cookies |
| `~/Library/Application Support/Firefox/` | פרופיל Firefox + סיסמאות |
| `~/Library/Keychains/` | Keychain — כל הסיסמאות של macOS |
| `~/.ssh/` | מפתחות SSH |
| `~/.gnupg/` | מפתחות GPG |
| `~/.openclaw/credentials/` | API tokens של OpenClaw |
| `~/.openclaw/openclaw.json` | הקונפיגורציה עצמה |
| `/etc/` | קבצי מערכת |
| `/System/` | קבצי מערכת macOS |

### איך להגן?

נכון לגרסה הנוכחית, ההגנה העיקרית היא:
1. **`tools.elevated: false`** — מונע גישת admin
2. **`tools.deny: ["gateway"]`** — מונע שינוי הגדרות
3. **הרשאות קבצים** — `chmod 700` / `icacls` על תיקיית `.openclaw`
4. **אל תתקין skills לא מוכרים** — ראה חלק ה'

> **הערה:** הגדרת `deniedPaths` ו-`allowedPaths` ברמת הקונפיג עדיין בפיתוח (GitHub Issue #5948, #12202).
> עד שתתמך רשמית, ההגנה מתבססת על הרשאות מערכת הפעלה ועל הגבלת הכלים.

---

## חלק ה' — כללי זהירות לשימוש יומיומי

### Skills — אל תתקין בעיוור

ClawHub (מאגר ה-skills) נמצא תחת מתקפה מתמשכת:
- **335 skills זדוניים** נמצאו בפברואר 2026 (מקור: The Hacker News)
- Skills מתחזים לחבילות לגיטימיות (typosquatting)
- חלקם מתקינים malware (Atomic Stealer על macOS)

**כללים:**
1. לפני התקנת skill — **קרא את הקוד שלו**
2. בדוק מי היוצר ומתי נוצר (חשבונות חדשים = חשוד)
3. בדוק כמה הורדות יש לו
4. העדף skills מאומתים (verified) בלבד
5. אם לא בטוח — **אל תתקין**

### מפתחות API

- שמור **רק** בתיקיית `~/.openclaw/credentials/`
- **לעולם** אל תשים מפתחות בתוך קבצי workspace
- **לעולם** אל תשים מפתחות בסקריפטים (כמו ב-shell scripts)
- השתמש ב-environment variables:
  ```bash
  export GROQ_API_KEY="your_key_here"
  export ANTHROPIC_API_KEY="your_key_here"
  ```

### חיבורים חיצוניים

- **מותר בבטחה:** WhatsApp, Telegram, Discord, Slack
- **בזהירות:** חיבור למייל (הסוכן יכול לקרוא הודעות רגישות)
- **לא מומלץ:** חיבור לחשבון בנק, ארנק קריפטו, אתרים ממשלתיים

### ניטור שוטף

בדוק מדי פעם:
```bash
# מה הסוכן כותב לעצמו
cat ~/.openclaw/workspace/memory/*.md

# מה ה-heartbeat שלו
cat ~/.openclaw/workspace/HEARTBEAT.md

# בדיקת אבטחה
openclaw security audit --deep
```

---

## חלק ו' — פתרון בעיות נפוצות

### שגיאת node-gyp / Visual Studio (Windows)

```
npm error gyp ERR! find VS You need to install the latest version of Visual Studio
```

**פתרון:**
```bash
npm install -g --ignore-scripts openclaw@latest
```

### Gateway not running

```
WARN: gateway.probe_failed
```

**פתרון:** זה נורמלי לפני שמריצים `openclaw onboard --install-daemon`. אחרי ההפעלה זה ייעלם.

### Invalid config

```
Invalid config at ~/.openclaw/openclaw.json
```

**פתרון:**
```bash
openclaw doctor --fix
```

### Memory search not working

```
Memory search is enabled but no embedding provider is configured
```

**פתרון — אחת מהאפשרויות:**
```bash
# אפשרות 1 — הגדר OpenAI API key
export OPENAI_API_KEY="your_key"

# אפשרות 2 — השבת memory search
openclaw config set agents.defaults.memorySearch.enabled false
```

---

## חלק ז' — סיכום ההגנות

| הגנה | מה זה עושה | סטטוס |
|---|---|---|
| `bind: "loopback"` | Gateway נגיש רק מ-localhost | מופעל |
| `auth.token` | חיבור דורש טוקן | מופעל |
| `elevated: false` | חסימת הרשאות admin | מופעל |
| `deny: ["gateway"]` | הסוכן לא משנה את הקונפיג שלו | מופעל |
| `redactSensitive: "tools"` | צנזור מידע רגיש ב-logs | מופעל |
| `mdns: "minimal"` | חשיפה מינימלית ברשת | מופעל |
| הרשאות קבצים | רק המשתמש ניגש ל-.openclaw | מופעל |

### מה מותר לסוכן:
- גישה מלאה לקבצי workspace
- גלישה באינטרנט
- הרצת git, npm, node, python, pip, curl
- Sub-agents ומשימות מתוזמנות (cron)
- חיפוש באינטרנט

### מה חסום:
- שינוי הקונפיגורציה של עצמו
- הרצה עם הרשאות admin/root
- גישה ל-credentials ישירות

---

## משאבים

- [OpenClaw Docs](https://docs.openclaw.ai)
- [OpenClaw Security Guide](https://docs.openclaw.ai/gateway/security)
- [OpenClaw GitHub](https://github.com/openclaw/openclaw)
- [CrowdStrike Advisory](https://www.crowdstrike.com/en-us/blog/what-security-teams-need-to-know-about-openclaw-ai-super-agent/)
- [Microsoft Security Blog](https://www.microsoft.com/en-us/security/blog/2026/02/19/running-openclaw-safely-identity-isolation-runtime-risk/)

---

*נוצר בעזרת Claude Code — פברואר 2026*
