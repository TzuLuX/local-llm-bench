import argparse
import os
import sys

import store


def format_task(task):
    mark = "x" if task["done"] else " "
    return f"[{mark}] {task['id']} {task['title']}"


def main(argv=None):
    parser = argparse.ArgumentParser(prog="todo")
    parser.add_argument("--file", default=os.environ.get("TODO_FILE", "todo.json"))
    sub = parser.add_subparsers(dest="command", required=True)
    p_add = sub.add_parser("add")
    p_add.add_argument("title")
    sub.add_parser("list")
    p_done = sub.add_parser("done")
    p_done.add_argument("id", type=int)
    args = parser.parse_args(argv)

    tasks = store.load(args.file)
    if args.command == "add":
        task = store.add_task(tasks, args.title)
        store.save(args.file, tasks)
        print(f"added {task['id']}")
    elif args.command == "list":
        for task in tasks:
            print(format_task(task))
    elif args.command == "done":
        try:
            store.mark_done(tasks, args.id)
        except KeyError:
            print(f"no such task: {args.id}", file=sys.stderr)
            return 1
        store.save(args.file, tasks)
        print(f"done {args.id}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
