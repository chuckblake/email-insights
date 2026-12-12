---
title: Data Layer pitfalls — repeated repair causes
domain: data
status: active
---

# Data Layer pitfalls — repeated repair causes

## What it is

One-line rules for mistakes that already cost a cb terminal run a repair round in this area; each names the run it came from. Read them before planning or changing code here.

## Rules

- Never name an Active Record class method allocate or reuse another Class or ActiveRecord core method name; Active Record calls them to load records. — origin: EMA-10, run a820dcb6
