// The only Projects v2 operations that may run with the board credential (#29). Dependency-free, so lib/app-token.mjs can enforce
// the allow-list without importing the board library. A GraphQL document runs with the board credential only when it is one of
// these exact strings (variables carry every value); a `gh project` call only with one of these subcommands. Nothing else, ever.

export const BOARD_SUBCOMMANDS = ['list', 'field-list', 'field-create', 'item-add', 'item-edit', 'item-archive', 'create', 'link'];

const FIELD_VALUES = `fieldValues(first:30){nodes{__typename
    ... on ProjectV2ItemFieldSingleSelectValue{name field{... on ProjectV2FieldCommon{name}}}
    ... on ProjectV2ItemFieldTextValue{text field{... on ProjectV2FieldCommon{name}}}
    ... on ProjectV2ItemFieldDateValue{date field{... on ProjectV2FieldCommon{name}}}}}`;

export const ITEMS_QUERY = `query($owner:String!,$number:Int!,$after:String){user(login:$owner){projectV2(number:$number){id items(first:100,after:$after){
  pageInfo{hasNextPage endCursor} nodes{id content{__typename ... on Issue{number title url state labels(first:30){nodes{name}}}
  ... on PullRequest{number title url state} ... on DraftIssue{title}}
  ${FIELD_VALUES}}}}}}`;

// The board half of an issue read: its project items and their field values (the issue itself is read with the app identity).
export const ISSUE_ITEMS_QUERY = `query($id:ID!){node(id:$id){... on Issue{projectItems(first:20){nodes{id project{id number}
  ${FIELD_VALUES}}}}}}`;

export const FIELD_OPTIONS_QUERY = 'query($id:ID!){node(id:$id){... on ProjectV2SingleSelectField{options{id name color description}}}}';
export const UPDATE_FIELD_OPTIONS = 'mutation($f:ID!,$o:[ProjectV2SingleSelectFieldOptionInput!]!){updateProjectV2Field(input:{fieldId:$f,singleSelectOptions:$o}){projectV2Field{... on ProjectV2SingleSelectField{id}}}}';
export const VIEWS_QUERY = 'query($owner:String!,$number:Int!){user(login:$owner){projectV2(number:$number){views(first:50){nodes{id name layout filter}}}}}';
export const CREATE_VIEW = 'mutation($p:ID!,$n:String!,$l:ProjectV2ViewLayout!){createProjectV2View(input:{projectId:$p,name:$n,layout:$l}){projectV2View{id name layout filter}}}';
export const UPDATE_VIEW_FILTER = 'mutation($v:ID!,$f:String!){updateProjectV2View(input:{viewId:$v,filter:$f}){projectV2View{id}}}';
export const UPDATE_VIEW_FIELDS = 'mutation($v:ID!,$f:String!,$ids:[ID!]!){updateProjectV2View(input:{viewId:$v,filter:$f,configuration:{visibleFieldIds:$ids}}){projectV2View{id}}}';

export const BOARD_DOCUMENTS = new Set([ITEMS_QUERY, ISSUE_ITEMS_QUERY, FIELD_OPTIONS_QUERY, UPDATE_FIELD_OPTIONS, VIEWS_QUERY, CREATE_VIEW,
  UPDATE_VIEW_FILTER, UPDATE_VIEW_FIELDS]);

// Is this `gh` invocation (argv + stdin) an allow-listed board operation? Board GraphQL goes as `gh api graphql --input -` with a
// JSON body {query, variables}, so the whole document is checked, not a substring of argv.
export function boardOperationError(args = [], input) {
  if (args[0] === 'project') return BOARD_SUBCOMMANDS.includes(args[1]) ? null : `gh project ${args[1] ?? ''} não está na lista do quadro`;
  if (args.length === 4 && args[0] === 'api' && args[1] === 'graphql' && args[2] === '--input' && args[3] === '-') {
    let body;
    try { body = JSON.parse(input ?? ''); } catch { return 'corpo GraphQL ilegível'; }
    const keys = Object.keys(body ?? {}).sort().join(',');
    if (keys !== 'query,variables' && keys !== 'query') return 'corpo GraphQL com campos além de query/variables';
    return BOARD_DOCUMENTS.has(body.query) ? null : 'documento GraphQL fora da lista do quadro';
  }
  return 'chamada fora da lista do quadro';
}
