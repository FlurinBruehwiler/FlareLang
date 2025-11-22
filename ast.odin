package compiler

import "core:fmt"

Ast_Node :: struct {
	type: Ast_Node_Typ,
	type_identifier: Token,
	parameters: []^Ast_Node,
	procedures: []^Ast_Node,
	condition: ^Ast_Node,
	else_statement: ^Ast_Node ,
	body: ^Ast_Node,
	statements: []^Ast_Node,
	identifier: ^Ast_Node,
	expression: ^Ast_Node,
	value: i32,
	stringIdentifier: string,
	symbol_table_index: int, //gets filled in later i guess,
	left: ^Ast_Node,
	operator: Token,
	right: ^Ast_Node,
	literal: Token,
	name: Token
}


Ast_Node_Typ :: enum {
	File,
	Procedure,
	Parameter,
	Return_Statement,
	If_Statement,
	Declaration_Statement,
	For_Statement,
	Assignement_Statement,
	Increment_Statement,
	Decrement_Statement,
	Block_Statement,
	Procedure_Invocation_Expression,
	Expression_Statement,
	Negate_Expression,
	Parenthesis_Expression,
	Number_Expression,
	Identifier_Expression,
	Binary_Expression,
	Literal_Expression
}


Parser :: struct {
	tokenizer: Tokenizer,
	lookahead: Token
}

Visitor :: struct {
	visit: proc(visitor: ^Visitor, node: Ast_Node, nesting: int) -> ^Visitor,
	data:  rawptr,
}


walk :: proc(v: ^Visitor, node: ^Ast_Node, nesting: int) {
	if node != nil {
		v->visit(node^, nesting);

		nesting := nesting + 1

		walk(v, node.condition, nesting)
		walk(v, node.else_statement, nesting)
		walk(v, node.expression, nesting)
		walk(v, node.identifier, nesting)
		walk(v, node.left, nesting)
		walk(v, node.right, nesting)
		walk(v, node.body, nesting)

		for &t in node.parameters {
			walk(v, t, nesting)	
		}

		for &t in node.procedures {
			walk(v, t, nesting)	
		}

		for t in node.statements {
			walk(v, t, nesting)	
		}
	}
}
