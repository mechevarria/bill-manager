# Changelog

## [1.4.0](https://github.com/mechevarria/bill-manager/compare/v1.3.0...v1.4.0) (2026-12-31)


### Features

* make calculations more clear ([2b69196](https://github.com/mechevarria/bill-manager/commit/2b69196fa089e73ccce236ac64e387e05d105d9f))
* run on the OpenJ9 docker image to reduce resource usage ([d40ae34](https://github.com/mechevarria/bill-manager/commit/d40ae34f39c557cb01e969b68bfbae78bf8371ee))


### Bug Fixes

* summary going beyond surrounding container ([f3db0f7](https://github.com/mechevarria/bill-manager/commit/f3db0f7fc73b66ddac97b72a73a2856da032ca7c))

## [1.3.0](https://github.com/mechevarria/bill-manager/compare/v1.2.2...v1.3.0) (2026-12-23)


### Features

* new flag for income to be either personal or shared ([6b62a39](https://github.com/mechevarria/bill-manager/commit/6b62a39a90032bfee1fe2ab9c1103c7d74c67a59))

## [1.2.2](https://github.com/mechevarria/bill-manager/compare/v1.2.1...v1.2.2) (2026-12-06)


### Bug Fixes

* build dependency fixes from buildabot ([3f9d03f](https://github.com/mechevarria/bill-manager/commit/3f9d03fb3c84cea107c365004bf0b5ca2a56b6dc))
* viewport fix for responsive and prevent scrollbar creation ([78f1b6b](https://github.com/mechevarria/bill-manager/commit/78f1b6b0b09be88b9a8e620d744df96f7eb71376))

## [1.2.1](https://github.com/mechevarria/bill-manager/compare/v1.2.0...v1.2.1) (2026-11-19)


### Bug Fixes

* font was too small and not in line with Lara them defaults ([ab07eb4](https://github.com/mechevarria/bill-manager/commit/ab07eb4b0f9b2effde191fea5973f87c57a350ac))

## [1.2.0](https://github.com/mechevarria/bill-manager/compare/v1.1.1...v1.2.0) (2026-11-09)


### Features

* support the primevue license parameter ([fd6cd3b](https://github.com/mechevarria/bill-manager/commit/fd6cd3b2b770d89d59bf61cc5d84da3c92b3bb2b))
* use latest lara default primevue styling. do not use custom colors ([ab9ce7c](https://github.com/mechevarria/bill-manager/commit/ab9ce7cf42d0a5c1ab9972ed302b48db1f41c488))

## [1.1.1](https://github.com/mechevarria/bill-manager/compare/v1.1.0...v1.1.1) (2026-11-09)


### Bug Fixes

* don't export port 8080 since it conflicts with the admin console ([74e2e1c](https://github.com/mechevarria/bill-manager/commit/74e2e1c34706176ab5803e6d8b2c6998dd2f4c11))
* make logging consistent with other services on nas ([85ef680](https://github.com/mechevarria/bill-manager/commit/85ef6807dbb39a85de2125904d07f5f56e7859f3))
* performance fixes for mysql and moving to supported image ([1eaf024](https://github.com/mechevarria/bill-manager/commit/1eaf02489583fd1f329b6a5b7c3ba96231a3fb27))

## [1.1.0](https://github.com/mechevarria/bill-manager/compare/v1.0.0...v1.1.0) (2026-10-11)


### Features

* add semvar version releases ([1ad951e](https://github.com/mechevarria/bill-manager/commit/1ad951ee23d5762cac6f9bc701d19043b9149749))
* update to latest springboot and update to latest LTS Java 25 ([f72518c](https://github.com/mechevarria/bill-manager/commit/f72518c91132038e523249177e163752bda1cbae))


### Bug Fixes

* ensure running from local directory ([e6ac01c](https://github.com/mechevarria/bill-manager/commit/e6ac01c189ecf733b86cf33ebcea86adf7d5fd1e))
* ignore local files on macos ([f267f04](https://github.com/mechevarria/bill-manager/commit/f267f04b7c69a7e5ead9e37c6f54c2a2d372d1c3))
* update dependencies to minor versions ([491279e](https://github.com/mechevarria/bill-manager/commit/491279efc7d65606de8df1d2fcb6a1b88b9bac4c))
