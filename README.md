An exerimental wrapper around the official Dart/Flutter test runner, using the
nocterm package to provide a nice stateful test runner in the terminal.

This will likely never be published to pub, it is more experimental than
anything, to use it depend on it via git:

```
dependencies:
  noctest:
    git:
      url: https://github.com/jakemac5354/noctest
```

Then, you can run `dart run noctest` to start the test runner.

## Known Issues

There is a known issue where on mac it will not reset the terminal back to a
good state on exit, you can run `tset` to reset your terminal.