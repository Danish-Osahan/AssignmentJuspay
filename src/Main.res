// Entry point: load CSS, mount <App /> into #root.
%%raw("import './index.css'")

switch ReactDOM.querySelector("#root") {
| Some(root) => ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(<App />)
| None => () // no #root in the page: nothing to mount
}
