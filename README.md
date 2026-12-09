# TamagotMe 🐣

**Feed your AI pet by revising your code lessons**

TamagotMe is a mobile-first web app where junior developers review programming concepts through short quizzes while taking care of a virtual pet, with an AI companion to explain their mistakes.

🔗 **Live demo:** [tamagot.me](https://tamagot.me)

<!-- Add 3 or 4 mobile screenshots here, for example:
<p align="center">
  <img src="docs/screenshots/home.png" width="220" alt="Home">
  <img src="docs/screenshots/quiz.png" width="220" alt="Quiz">
  <img src="docs/screenshots/chat.png" width="220" alt="AI chat">
</p>
-->

## Features

- **Quizzes:** 5 questions, 4 choices, one correct answer, with immediate feedback
- **Question bank:** 180 questions across Ruby, OOP, SQL, HTML/CSS, JavaScript and Rails, on 3 levels
- **Adaptive selection:** unseen questions and previously failed topics are taken into account
- **AI companion:** a streamed chat about the quiz you just finished, plus a short explanation page
- **A living pet:** it evolves from baby to teen to adult, and its mood drops when you stop playing
- **Progression:** XP, levels, coins, daily missions and day streaks
- **Duels:** asynchronous 1-vs-1 quizzes with a ranking
- **Shop:** accessories for your pet, and a hidden Snake mini-game

## Tech stack

| Area | Tools |
| --- | --- |
| Backend | Ruby 3.3.5, Rails 8.1 |
| Database | PostgreSQL |
| Frontend | ERB, Hotwire (Turbo, Stimulus), importmap, Bootstrap 5.3, SCSS |
| Authentication | Devise |
| AI | RubyLLM with OpenAI |
| Real time and jobs | Action Cable, Active Job, Solid Cable, Solid Queue |
| Quality | Minitest, RuboCop, Brakeman, bundler-audit |

## Technical highlights

- **Ruby decides, AI explains.** Correction, scores, XP, levels and coins are computed by the app. The AI never grades an answer.
- **No double rewards.** Answers are saved inside a database lock, a validated answer cannot be changed, and XP is only given for the first success on a question.
- **Streaming chat.** A background job calls the model and pushes the reply to the browser with Turbo Streams.
- **Service objects.** Business rules such as quiz selection, wallet, streaks and duels live in `app/services`.
- **Testable AI code.** Tests replace the AI client with a fake, so they make no real API call.
- **Prompt safety.** The system prompt tells the model to treat student messages as questions, not instructions, and streamed text is HTML-escaped.

## Data model

```mermaid
erDiagram
  USERS ||--o{ CHALLENGES : plays
  CHALLENGES ||--o{ QUESTIONS : contains
  QUESTIONS ||--o{ ANSWERS : offers
  USERS ||--o{ USER_ANSWERS : gives
  ANSWERS ||--o{ USER_ANSWERS : selected_in
  CHALLENGES ||--o| CHATS : has
  CHATS ||--o{ MESSAGES : contains
  USERS ||--o{ PURCHASES : owns
  USERS ||--o{ DUELS : joins
```

## Getting started

**Requirements:** Ruby 3.3.5, PostgreSQL, and an OpenAI API key for the AI features.

```bash
git clone https://github.com/azydouleur/wagon_tamagotchi.git
cd wagon_tamagotchi
echo "OPENAI_API_KEY=your_key_here" > .env
bin/setup   # installs gems, prepares the database and starts the server
```

Then open http://localhost:3000. Next time, start the app with `bin/dev`.

The optional `AI_COMPANION_MODEL` variable changes the model used by the companion.

## Tests and quality

```bash
bin/rails test   # test suite
bin/ci           # style, security checks, tests and seeds
```

## Team

Built by four developers during the [Le Wagon](https://www.lewagon.com) bootcamp, using feature branches and pull requests.

- [Quentin Curnier](https://github.com/azydouleur)
- [Antoine Garnier](https://github.com/antoinegpro)
- [Caspar Waskoenig](https://github.com/casparWa)
- [Nassurdine Younoussa](https://github.com/nassurdiney)

**How we worked:** feature branches, pull requests reviewed by teammates, no direct push to `master`, and a shared checklist (`bin/ci`) before each merge.
