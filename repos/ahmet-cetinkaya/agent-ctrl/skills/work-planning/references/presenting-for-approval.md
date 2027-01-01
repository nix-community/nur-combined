# Presenting for Approval

For every message that asks the user to approve a plan or a spec, a revised one included. The user decides from the message and the opened document, so both must be readable without the discussion that led to them.

## The message

Write it in the user's language, for a reader who has not opened the document. After a revision, present the whole document again, not only what changed. Say, in this order:

| Part | Plan | Spec |
| --- | --- | --- |
| **Outcome** | what will be different for the user, and why it is worth doing | what users will be able to do, and which problem that solves |
| **Content** | what will happen, in order, as a few plain steps; group the tasks | the behaviors in plain sentences, the most important first; group the requirements |
| **Impact** | what is touched, what is interrupted or can be lost, and how to go back | what existing behavior changes, what stays as it is, and how success is measured |
| **The user's part** | what the user has to do or decide, and which steps ask again before they run | the assumptions made for the user, and the open questions |
| **Left out** | what the plan does not do that the user could expect | the same, for the spec |

Explain in plain words, at first use, every technical term that the decision depends on. Leave out identifiers, file lists, and review findings that do not change the decision; they stay in the document. Match the length to the document: a small one takes a few sentences and skips the parts that have nothing to say. End with the approval question.

## The document

Before sending the message, open the document in the user's browser, rendered as GitHub renders it:

```bash
bun <skill-directory>/scripts/open-markdown.mjs <plan.md or SPEC.md>
```

`<skill-directory>` is the folder of `work-planning`. The script prints a `file://` URL. Put that URL in the message in full, as a link whose text is also the URL, so it opens with a click in any terminal; a bare path or a file name is not enough. Run it again after each revision: the URL stays the same and shows the new text.

Open an HTML document directly instead. When the run has no user or no desktop, pass `--no-open` and give the URL. When the script fails, say that the document could not be opened and give its absolute path.
