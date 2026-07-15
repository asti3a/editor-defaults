# editor-defaults

A small starter repo for shared editor defaults. The rules live in .editorconfig and can be rendered into another project with a Bash script.

Run the checks before copying anything:

```bash
./tests/test-apply.sh
```

Then apply the defaults into a target directory:

```bash
./bin/apply-editor-defaults.sh --target ~/projects/demo
```

The generated file is plain .editorconfig, so any editor that supports EditorConfig can read it.
