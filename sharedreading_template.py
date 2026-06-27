#!/usr/bin/env python3
"""
SharedReading 模板引擎 — 安全替换 {{PLACEHOLDER}}
处理所有特殊字符（换行、斜杠、引号等），sed 做不到的事交给我。
用法: python3 sharedreading_template.py <template> <output> KEY1=VALUE1 KEY2=VALUE2 ...
值可以包含任意字符，包括换行符、斜杠等。
"""

import sys
import os


def main():
    if len(sys.argv) < 4:
        print("Usage: template.py <template> <output> KEY=VALUE...", file=sys.stderr)
        sys.exit(1)

    template_path = sys.argv[1]
    output_path = sys.argv[2]

    if not os.path.exists(template_path):
        print(f"Template not found: {template_path}", file=sys.stderr)
        sys.exit(1)

    with open(template_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # 解析 KEY=VALUE 参数（值可能包含 = 号，只按第一个 = 分割）
    for arg in sys.argv[3:]:
        eq_idx = arg.find('=')
        if eq_idx == -1:
            continue
        key = arg[:eq_idx]
        value = arg[eq_idx + 1:]
        placeholder = '{{' + key + '}}'
        content = content.replace(placeholder, value)

    # 写入输出文件
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    with open(output_path, 'w', encoding='utf-8') as f:
        f.write(content)


if __name__ == '__main__':
    main()
