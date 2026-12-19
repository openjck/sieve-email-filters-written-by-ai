require [
  "include",
  "environment",
  "variables",
  "relational",
  "comparator-i;ascii-numeric",
  "spamtest",
  "fileinto",
  "imap4flags",
  "extlists"
];

# Generated: When using Proton Mail, do not run this script on spam messages.
if allof (
  environment :matches "vnd.proton.spam-threshold" "*",
  spamtest :value "ge" :comparator "i;ascii-numeric" "${1}"
) {
  return;
}

# This is the folder that matching messages should be moved to.
set "folder" "Filtered out by AI";

# ==========================================================
# Feedback-request scoring filter.
# Sieve has no arithmetic, so points are tallied by
# appending one "x" per point, then measuring string
# length. 1 point = 10 on a 0-100 scale.
# Threshold: 10 normally, 13 if penalty signals appear.
#
# Apostrophe note: real subjects use straight (') and curly
# (’) apostrophes interchangeably. Phrases containing an
# apostrophe are written as :matches wildcards with "*" in
# the apostrophe's place so both forms (and none) match.
# ==========================================================

# ---- Hard vetoes: never score these ----

# Reply-shaped vetoes are guarded by a bulk-mail marker check:
# survey platforms (Medallia, Zendesk CSAT) inject In-Reply-To /
# References to thread their asks into real conversations, but
# they also carry markers no human reply ever does. A message
# with any bulk marker does not get the reply vetoes.

# Genuine replies carry In-Reply-To and no bulk markers.
if allof (
  exists "in-reply-to",
  not anyof (
    exists "list-unsubscribe",
    exists "feedback-id",
    exists "x-feedback-id",
    header :contains "auto-submitted" "auto-",
    header :contains "precedence" [
      "bulk",
      "list",
      "junk"
    ]
  )
) {
  return;
}

# Reply/forward subject prefixes. :matches anchors to the whole
# subject, so a mid-subject "re:" cannot trigger this. Same
# bulk-marker guard: marketers fake "Re:" prefixes, humans
# forwarding mail carry no bulk markers.
if allof (
  header :matches "subject" [
    "re:*",
    "re :*",
    "fw:*",
    "fw :*",
    "fwd:*",
    "fwd :*"
  ],
  not anyof (
    exists "list-unsubscribe",
    exists "feedback-id",
    exists "x-feedback-id",
    header :contains "auto-submitted" "auto-",
    header :contains "precedence" [
      "bulk",
      "list",
      "junk"
    ]
  )
) {
  return;
}

# Mail from anyone in your Proton contacts is never scored,
# unless the message itself says no human wrote it. Proton
# saves contacts automatically when you reply to someone, so
# replying to a help desk puts the help desk's address in
# your contacts. Its later satisfaction surveys are machine-
# generated (Zendesk sends "Auto-Submitted: auto-generated")
# and should still be scored. Personal mail never carries
# these markers. List-Unsubscribe and Precedence are not used
# here, since a contact's newsletter or mailing-list post may
# carry them and still deserve protection.
if allof (
  header :list "from" ":addrbook:personal",
  not anyof (
    header :contains "auto-submitted" "auto-",
    exists "feedback-id",
    exists "x-feedback-id"
  )
) {
  return;
}

# Code review, workplace review, and application-status language.
if header :contains "subject" [
  "review requested",
  "requested changes",
  "changes requested",
  "code review",
  "pull request",
  "merge request",
  "performance review",
  "peer review",
  "under review",
  "being reviewed",
  "review your application"
] {
  return;
}

set "tally" "";
set "neg" "";

# ---- Positive signals: subject phrases ----

# Near-certain tells. +10 = instant trigger.
# "would you rate" covers "How would you rate the support you
# received?" (stock Zendesk CSAT subject) and every "how/where
# would you rate X" variant regardless of what X is.
if anyof (
  header :contains "subject" [
    "how did we do",
    "how are we doing",
    "tell us how we did",
    "how likely are you to recommend",
    "would you rate"
  ],
  header :matches "subject" [
    "*how*d we do*"
  ]
) {
  set "tally" "${tally}xxxxxxxxxx";
}

# Very strong. +8
# Includes "<verb> feedback" asks ("Please provide feedback for
# your items", "Leave feedback for your purchase"). Marketplaces
# use these for post-purchase rating requests, and the bare
# "feedback" keyword (+6) plus List-Unsubscribe (+2) alone stops
# just short of the threshold.
if header :contains "subject" [
  "rate your",
  "rate us",
  "rate our",
  "please rate",
  "how satisfied",
  "leave a review",
  "leave us a review",
  "write a review",
  "leave your review",
  "take our survey",
  "take a quick survey",
  "take a short survey",
  "take this survey",
  "complete our survey",
  "review your recent",
  "how was your",
  "share your feedback",
  "share your thoughts",
  "share your experience",
  "share your opinion",
  "give us your feedback",
  "give feedback",
  "give your feedback",
  "provide feedback",
  "provide your feedback",
  "provide us feedback",
  "provide us with feedback",
  "leave feedback",
  "leave your feedback",
  "leave us feedback",
  "your feedback is important"
] {
  set "tally" "${tally}xxxxxxxx";
}

# Past-tense questions about something the recipient already
# experienced (a movie, meal, event, purchase, stay). These
# open a post-experience rating ask whose actual survey link
# lives only in the body. Present tense ("how do you like")
# is left out: marketing uses it for preference questions
# ("How do you like your coffee?") that aren't feedback asks.
# Mail from contacts is vetoed above, so a friend asking
# "how did it go?" is not scored.
#
# Post-purchase "expectations" questions ("Did <product> meet
# your expectations?") belong here too: retailers put the
# product name in the middle, so only the trailing phrase is
# stable. "Exceed your expectations" is left out because
# marketing copy uses it as a promise, not a question. +8
if header :contains "subject" [
  "did you like",
  "did you enjoy",
  "what did you think",
  "how did it go",
  "meet your expectations",
  "met your expectations",
  "meeting your expectations",
  "live up to your expectations",
  "lived up to your expectations",
  "happy with your purchase"
] {
  set "tally" "${tally}xxxxxxxx";
}

# Strong. +7
if anyof (
  header :contains "subject" [
    "help us improve",
    "your feedback matters",
    "your opinion matters",
    "your opinion counts",
    "we would love your feedback",
    "we would love to hear",
    "love to hear from you",
    "was your issue resolved",
    "did we resolve"
  ],
  header :matches "subject" [
    "*we*d love your feedback*",
    "*we*d love to hear*"
  ]
) {
  set "tally" "${tally}xxxxxxx";
}

# Backward-looking references to a finished support contact.
# Help-desk CSAT asks (often sent by Zendesk-style platforms
# with a faked "Re:" prefix and threading headers) commonly
# use subjects like "Re: Your recent support request" and
# carry the actual rating ask only in the body. Real ticket
# replies are titled after the customer's own subject, and
# acknowledgements say "your support request", not "recent".
# Combined with "your recent" (+2 below) this reaches the
# threshold on its own. +8
if header :contains "subject" [
  "recent support",
  "recent interaction"
] {
  set "tally" "${tally}xxxxxxxx";
}

# Solid single keywords. +6
if header :contains "subject" [
  "feedback",
  "questionnaire",
  "satisfaction",
  "your opinion",
  "your input"
] {
  set "tally" "${tally}xxxxxx";
}

# "survey" gets its own block so that land-surveying language
# ("Surveying", "Surveyor") doesn't count as a survey ask. A
# plain :contains would match those, and a word-boundary
# approach (like "review" below) would miss punctuation cases
# such as "Survey:" or "[Survey]", so the surveying words are
# excluded instead. +6
if allof (
  header :contains "subject" "survey",
  not header :contains "subject" [
    "surveying",
    "surveyor"
  ]
) {
  set "tally" "${tally}xxxxxx";
}

# Suggestive fragments. +5
if header :contains "subject" [
  "tell us",
  "what you think",
  "your thoughts",
  "we value your",
  "share your",
  "hear from you"
] {
  set "tally" "${tally}xxxxx";
}

# Post-experience thank-yous: the classic opener for review
# requests whose actual ask lives only in the body.
# Deliberately excludes "thank you for your order/purchase"
# (too transactional). +5
if header :contains "subject" [
  "thank you for joining",
  "thanks for joining",
  "thank you for visiting",
  "thanks for visiting",
  "thank you for attending",
  "thanks for attending",
  "thank you for coming",
  "thanks for coming",
  "thank you for dining",
  "thanks for dining",
  "thank you for staying",
  "thanks for staying",
  "thank you for stopping by",
  "thanks for stopping by",
  "thank you for your visit",
  "thanks for your visit"
] {
  set "tally" "${tally}xxxxx";
}

# Weak context words. +4
if header :contains "subject" [
  "your experience",
  "your visit",
  "your stay",
  "recommend us",
  "your rating",
  "star rating"
] {
  set "tally" "${tally}xxxx";
}

# "review"/"reviews" as a standalone word, approximated with
# wildcards: at the start, at the end, or between spaces.
# Misses punctuation-adjacent cases like "(review)", but
# excludes "preview", "reviewed", "reviewing". +3
if header :matches "subject" [
  "review",
  "reviews",
  "review *",
  "reviews *",
  "* review",
  "* reviews",
  "* review *",
  "* reviews *"
] {
  set "tally" "${tally}xxx";
}

# "takes 2 minutes", "30 seconds", "2-minute survey" etc.
# "?" matches exactly one character (not digit-specific,
# but close enough for a +2 signal). +2
if header :matches "subject" [
  "* ? minute*",
  "* ?? minute*",
  "* ?-minute*",
  "* ??-minute*",
  "* ? mins*",
  "* ?? mins*",
  "* ? seconds*",
  "* ?? seconds*"
] {
  set "tally" "${tally}xx";
}

# +2
if header :contains "subject" [
  "your recent"
] {
  set "tally" "${tally}xx";
}

# "What's next" follow-up hook, common in post-visit review
# asks. Wildcard covers straight/curly/missing apostrophes. +2
if header :matches "subject" [
  "*what*s next*"
] {
  set "tally" "${tally}xx";
}

# ---- Positive signals: sender ----

# Entire local part advertises the purpose. +8
if address :localpart :is "from" [
  "feedback",
  "survey",
  "surveys",
  "review",
  "reviews",
  "nps",
  "voc",
  "customerfeedback",
  "customer-feedback",
  "customervoice",
  "customer-voice"
] {
  set "tally" "${tally}xxxxxxxx";
}

# Survey and review platforms. +8
# Many of these (Judge.me, Yotpo, Okendo, Stamped, Trustpilot
# invitations) send as the merchant's own address, so the
# From domain alone misses them. Their fingerprints survive in
# the List-Unsubscribe URL, Message-ID, Sender, and Return-Path,
# which point back at the platform (Judge.me's Message-IDs
# look like <...@judgeme-worker-ecs.mail>, hence "judgeme-").
# Those headers are matched on full domain names only: bare
# words like "podium" or "delighted" could turn up in an
# unrelated URL or ID.
if anyof (
  header :contains [
    "list-unsubscribe",
    "message-id",
    "sender",
    "return-path"
  ] [
    "qualtrics.com",
    "medallia.com",
    "surveymonkey.com",
    "momentive.ai",
    "delighted.com",
    "trustpilot.com",
    "bazaarvoice.com",
    "getfeedback.com",
    "asknicely.com",
    "typeform.com",
    "alchemer.com",
    "surveygizmo.com",
    "birdeye.com",
    "podium.com",
    "yotpo.com",
    "feefo.com",
    "reviews.io",
    "judge.me",
    "judgeme-",
    "stamped.io",
    "okendo.io"
  ],
  address :domain :contains "from" [
    "qualtrics",
    "medallia",
    "surveymonkey",
    "momentive",
    "delighted",
    "trustpilot",
    "bazaarvoice",
    "getfeedback",
    "asknicely",
    "typeform",
    "alchemer",
    "surveygizmo",
    "birdeye",
    "podium",
    "yotpo",
    "feefo",
    "reviews.io",
    "judge.me",
    "stamped.io",
    "okendo"
  ]
) {
  set "tally" "${tally}xxxxxxxx";
}

# Mixed-purpose booking/experience platforms: these relay
# review asks AND legitimate booking confirmations from the
# same address, so they get half the weight of the pure
# review platforms above. A confirmation from one of these
# (+4 domain, +2 noreply, +2 unsubscribe = 8) stays under
# the threshold; a review-flavored subject pushes it over.
# occsn.com = Occasion (venue booking, sends as the venue's
# name from no-reply@occsn.com). +4
if address :domain :contains "from" [
  "occsn.com"
] {
  set "tally" "${tally}xxxx";
}

# Local part merely contains a purpose word (feedback-noreply@ etc.). +4
if address :localpart :contains "from" [
  "feedback",
  "survey"
] {
  set "tally" "${tally}xxxx";
}

# Automated senders. Weak on its own. +2
if address :localpart :contains "from" [
  "noreply",
  "no-reply",
  "donotreply",
  "do-not-reply"
] {
  set "tally" "${tally}xx";
}

# Bulk-mail marker: nearly all feedback requests carry this,
# nearly no personal mail does. +2
if exists "list-unsubscribe" {
  set "tally" "${tally}xx";
}

# ---- Soft negative signals: raise the threshold ----
if header :contains "subject" [
  "receipt",
  "invoice",
  "payment",
  "statement",
  "password",
  "verification",
  "security alert",
  "tracking",
  "order confirm",
  "shipping confirm",
  "your order has",
  "booking confirm",
  "is confirmed",
  "appointment",
  "reservation",
  "boarding pass",
  "itinerary",
  "renewal",
  "job alert",
  "jobs in",
  "jobs near",
  "jobs for you",
  "more jobs",
  "new jobs",
  "is hiring",
  "now hiring"
] {
  set "neg" "${neg}xxx";
}

# ---- Decision ----
set :length "score" "${tally}";
set :length "penalty" "${neg}";

if string :value "ge" :comparator "i;ascii-numeric" "${penalty}" "3" {
  if string :value "ge" :comparator "i;ascii-numeric" "${score}" "13" {
    fileinto "${folder}";
    stop;
  }
} elsif string :value "ge" :comparator "i;ascii-numeric" "${score}" "10" {
  fileinto "${folder}";
  stop;
}
