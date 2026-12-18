# <name>

<description>

## Log

Where a `/logs` folder exists (AI_env provides one), <name> appends to
`/logs/<name>.log` one line per <events>: <what each line holds>, never
prompts, messages or session ids. Without the folder nothing is written.

## Install

<name> is not in the official plugin directory, so you add its GitHub repo as
a marketplace first. At the prompt of a Claude Code terminal session:

```
/plugin marketplace add https://github.com/<owner>/<name>
/plugin install <name>@<name>
```

Then pick a scope (user is first).

From a shell:

```
claude plugin marketplace add https://github.com/<owner>/<name>
claude plugin install <name>@<name>
```

## Develop

```
<develop commands>
```

## License

MIT
