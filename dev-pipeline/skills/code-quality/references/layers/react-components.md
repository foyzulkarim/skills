# React component rules

- Components render UI. Business logic, calculations, and data transforms go in hooks or plain functions outside the component.
- No data fetching directly inside a component body. Use the project's data hook or loader pattern.
- Do not derive state from props with `useEffect` + `setState`. Compute it during render or with `useMemo`.
- Keep components under 150 lines. Split by UI region when larger. For a component, this limit replaces the function-length prompt in `smells.md`.
- Props: 7 or fewer. Group related props into an object above that.
- Do not pass boolean props that switch between two very different renders (`<Card isCompact />` with two unrelated layouts). Make two components.
- Every `useEffect` has a cleanup when it subscribes, sets a timer, or starts a request.
- Lists use a stable `key` from the data, never the array index, unless the list is static.
- No inline object or array literals in JSX props of memoized children.
- Do not add a context provider for state used by only one subtree. Pass props.
