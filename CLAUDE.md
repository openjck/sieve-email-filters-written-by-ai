# Sieve email filters written by AI

This project contains Sieve filters for emails that are annoying but not
technically spam. Claude writes and maintains the filters. See `README.md` for
the list of filters. There is currently only one, but more may be added.

## All filters

### Typical request

I'll usually describe a recent false positive or false negative and share the
headers of the email involved. Fix the problem in the relevant filter in this
repo. If it isn't clear which filter I mean, ask.

### Changing a filter

- Change the filter in any way that best solves the problem, including
  re-architecting or rewriting it.
- Keep solutions general-purpose. A fix should handle many emails of the same
  kind, not just the one I most recently shared.
- Don't match on the email body. The filters run in Proton Mail, whose Sieve
  implementation can't do that.

### Privacy

The headers I share include private information, such as what I bought or where
I ate. I'm comfortable sharing that with you, but not with the public.

- Don't include any information about the email in commit messages, including
  the name of the business that sent it, unless that information is also obvious
  from the code changes.
- Don't save the headers I share, or details from them, in this repo.
- If the headers reveal a password, a private key, or anything else that would
  be a security lapse to share with anyone, tell me, so that I don't share it in
  the future.

### Handwritten filters

I also maintain simpler, handwritten filters in a separate project,
[sieve-email-filters](https://github.com/openjck/sieve-email-filters). If I give
you a filter that doesn't look like one from this repo, or looks like an old
version of one, tell me instead of writing any code.

## Feedback requests filter

`filters/feedback-requests/ai-filter.sieve` filters out requests for feedback,
such as surveys, ratings, and reviews. It should catch many kinds of feedback
requests from many kinds of senders.
