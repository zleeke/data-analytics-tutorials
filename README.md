# Data Analytics Tutorials

Welcome! This is the companion repo for my YouTube channel, [@zanderleeke](https://www.youtube.com/@zanderleeke), where I create beginner-friendly tutorials on **Power Query, SQL, and Python** for working data analysts.

I'm a Data Analyst working in property & casualty insurance, and every video tackles a real-world analytics problem — not just abstract theory. This repo is where I share the code, queries, and sample data from those videos so you can follow along, download it, and use it in your own projects.

## 🔎 Finding the Code for a Video

Each video gets its own folder under `series/`, organized by topic:

```
series/
├── power-query/    # Power Query tutorials
├── sql/            # SQL tutorials
└── python/         # Python tutorials
```

Inside a video's folder you may find:
- **`script.md`** — the outline for the video (mostly for my own reference)
- **Shareable code files** (e.g. `fnLookupValue.pq`, a `.md` with the SQL/Python code) — ready to copy and use
- **Sample data** (CSV files) and a `data_generator.py` script if the demo used synthetic data

If a video mentioned code or a downloadable file, check that video's title against the folder names under `series/` to find it.

## 📺 More From the Channel

- YouTube: [@zanderleeke](https://www.youtube.com/@zanderleeke)
- LinkedIn: [zleeke1](https://www.linkedin.com/in/zleeke1)
- New videos twice a week (Tuesdays & Fridays)
- Topics: Power Query data transformation, SQL portfolio projects, and Python for data analytics

If a video helped you out, consider subscribing or leaving a comment — I read every one!

---

## 📁 Repository Structure (For the Curious)

```
.
├── README.md                 # This file
├── videos/                  # Published videos tracking
│   └── videos.csv          # Master list of all published videos
├── series/                 # Content series & scripts
│   ├── power-query/        # Power Query series (planning + scripts)
│   ├── sql/                 # SQL series (planning + scripts)
│   └── python/              # Python series (planning + scripts)
├── analytics/              # YouTube analytics data
│   ├── channel_stats.csv   # Overall channel statistics
│   ├── video_stats.csv     # Individual video statistics
│   └── fetch_analytics.py  # Script to pull data from YouTube API
├── docs/                   # Documentation
│   ├── setup.md           # Setup instructions
│   ├── workflow.md        # Content creation workflow
│   └── api_setup.md       # YouTube API setup guide
└── requirements.txt        # Python dependencies
```

