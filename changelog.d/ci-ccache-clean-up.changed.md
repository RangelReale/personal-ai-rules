- `cpp-ci.yml` drops from its ccache cache what a successful build did not use, so saved caches no longer
  grow with every push to master.
