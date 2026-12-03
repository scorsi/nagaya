def only($k): (keys - $k) == [];
(only(["name", "steps"]) and .name == $name and (.steps | length > 0))
and all(.steps[];
  (keys | length) as $n
  | if has("push") then
      (.push | only(["first_seq", "count", "token", "node", "invalid_at", "stream"]) and has("first_seq") and has("count"))
      and (.push.token // "valid" | IN("valid", "none", "unknown", "other-node"))
      and (.push.node // "self" | IN("self", "other"))
      and (.push.stream // "a" | IN("a", "b"))
      and ($n == 1 or (has("expect") and $n == 2 and (.expect | only(["status", "acked_seq", "record_index", "reason"]) and has("status"))))
    elif has("check") then $n == 1 and (.check | only(["stored_seqs", "duplicates", "gaps"]))
    elif has("restart") then $n == 1 and .restart == {"kill": true}
    elif has("disk") then $n == 1 and (.disk == {"fill": true} or .disk == {"free": true})
    else false end)
