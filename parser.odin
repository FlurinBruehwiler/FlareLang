package compiler

import "core:fmt"
import "core:strconv"

parse :: proc(content: string, file_path: string) -> ^Ast_Node {
	tokenizer := create_tokenizer(content, file_path)

	parser: Parser
	parser.tokenizer = tokenizer
	advance_token(&parser)

	return parse_file(&parser)
}

parse_file :: proc(p: ^Parser) -> ^Ast_Node{
	procedures: [dynamic]^Ast_Node

	for {
		if p.lookahead.kind == .EOF {
			break
		}

		append(&procedures, parse_proc(p))
	}

	n, _ := new(Ast_Node)
	n.procedures = procedures[:]

	return n
}

parse_proc :: proc(p: ^Parser) -> ^Ast_Node{
	ast_procedure, n := new(Ast_Node)

	ast_procedure.type_identifier = parser_eat(p, .Identifier)
	ast_procedure.name = parser_eat(p, .Identifier)

	parser_eat(p, .Open_Parenthesis)

	parameters : [dynamic]^Ast_Node

	//parameters
	if p.lookahead.kind != .Close_Parenthesis {
		for {
			parameter, _ := new(Ast_Node) 

			parameter.type_identifier = parser_eat(p, .Identifier)
			parameter.name = parser_eat(p, .Identifier)

			append(&parameters, parameter)
			
			if p.lookahead.kind == .Close_Parenthesis {
				break
			}

			parser_eat(p, .Comma)
		}
	}

	

	ast_procedure.parameters = parameters[:]

	parser_eat(p, .Close_Parenthesis)

	ast_procedure.body = parse_block_statement(p)

	return ast_procedure
}

parse_return_statement :: proc(p: ^Parser) -> ^Ast_Node {
	parser_eat(p, .Return)

	n, _ := new(Ast_Node)

	if p.lookahead.kind != .Semicolon {
		n.expression = parse_expression(p)
	}

	parser_eat(p, .Semicolon)

	return n
}

parse_statement :: proc(p: ^Parser) -> ^Ast_Node {

	#partial switch p.lookahead.kind {
		case .If:
			return parse_if_statement(p)
		case .Var:
			return parse_declaration_statement(p)
		case .For:
			return parse_for_statement(p)
		case .Open_Brace:
			return parse_block_statement(p)
		case .Return:
			return parse_return_statement(p)
	}

	expr := parse_expression(p)
	if p.lookahead.kind == .Equal {

		parser_eat(p, .Equal)
		right := parse_expression(p)
		parser_eat(p, .Semicolon)

		n, _ := new(Ast_Node)
		n.left = expr
		n.right = right
		return n
	}
	if p.lookahead.kind == .Increment {
		parser_eat(p, .Increment)
		parser_eat(p, .Semicolon)

		n, _ := new(Ast_Node)
		n.identifier = expr
		return n
	}
	if p.lookahead.kind == .Decrement {
		parser_eat(p, .Decrement)
		parser_eat(p, .Semicolon)

		n, _ := new(Ast_Node)
		n.identifier = expr
		return n
	}

	parser_eat(p, .Semicolon)

	n, _ := new(Ast_Node)
	n.expression = expr

	return n
}

parse_for_statement :: proc(p: ^Parser) -> ^Ast_Node {
	parser_eat(p, .For)
	parser_eat(p, .Open_Parenthesis)
	condition := parse_expression(p)
	parser_eat(p, .Close_Parenthesis)

	body := parse_statement(p)

	statement := new(Ast_Node)
	statement.condition = condition
	statement.body = body

	return statement
}

parse_procedure_invocation_expression :: proc(p: ^Parser, identifier: ^Ast_Node) -> ^Ast_Node {
	parser_eat(p, .Open_Parenthesis)

	parameters: [dynamic]^Ast_Node

	if p.lookahead.kind != .Close_Parenthesis {
		for {
			append(&parameters, parse_expression(p))

			if p.lookahead.kind == .Close_Parenthesis {
				break
			}

			parser_eat(p, .Comma)
		}
	}

	parser_eat(p, .Close_Parenthesis)

	statement := new(Ast_Node)
	statement.parameters = parameters[:]
	statement.identifier = identifier

	return statement
}

parse_declaration_statement :: proc(p: ^Parser) -> ^Ast_Node {
	parser_eat(p, .Var)

	identifier := parse_identifier(p)

	parser_eat(p, .Equal)

	expression := parse_expression(p)

	parser_eat(p, .Semicolon)

	statement := new(Ast_Node)
	statement.identifier = identifier
	statement.expression = expression

	return statement
}

parse_if_statement :: proc(p: ^Parser) -> ^Ast_Node {
	parser_eat(p, .If)
	parser_eat(p, .Open_Parenthesis)
	condition := parse_expression(p)
	parser_eat(p, .Close_Parenthesis)

	body := parse_statement(p)

	statement := new(Ast_Node)
	statement.condition = condition
	statement.body = body

	if p.lookahead.kind == .Else {
		parser_eat(p, .Else)
		if p.lookahead.kind == .If {
			statement.else_statement = parse_if_statement(p)
		}else{
			statement.else_statement = parse_block_statement(p)
		}
	}

	return statement
}

parse_block_statement :: proc(p: ^Parser) -> ^Ast_Node {
	parser_eat(p, .Open_Brace)

	statements: [dynamic]^Ast_Node

	for {
		if p.lookahead.kind == .Close_Brace {
			break
		}

		append(&statements, parse_statement(p))
	}

	parser_eat(p, .Close_Brace)

	statement := new(Ast_Node)
	statement.statements = statements[:]

	return statement
}

parse_expression :: proc(p: ^Parser) -> ^Ast_Node {
	return parse_binary_expression(p, -999)
}

parse_binary_expression :: proc(p: ^Parser, prev_prec: int) -> ^Ast_Node {
	expression := parse_unary_expression(p)

	for {
		prec := token_precedence(p, p.lookahead.kind)

		if prec == 0 { //0 means not an operator
			return expression
		}

		if prec <= prev_prec {
			return expression
		}

		op := p.lookahead
		parser_eat(p, op.kind)

		right := parse_binary_expression(p, prec)

		n, _ := new(Ast_Node)
		n.left = expression
		n.operator = op
		n.right = right

		expression = n
	}

	
	return expression
}

parse_identifier :: proc(p: ^Parser) -> ^Ast_Node {
	n, _ := new(Ast_Node)
	n.stringIdentifier = parser_eat(p, .Identifier).text
	return n
}

parse_unary_expression :: proc(p: ^Parser) -> ^Ast_Node {
	#partial switch p.lookahead.kind {
		case .Number:
			n, _ := new(Ast_Node)
			i, _ := strconv.parse_int(parser_eat(p, .Number).text)
			n.value = i32(i)
			return n
		case .Identifier:
			identifier := parse_identifier(p)

			if p.lookahead.kind == .Open_Parenthesis {
				return parse_procedure_invocation_expression(p, identifier)
			}

			return identifier
		case .Open_Parenthesis:

			parser_eat(p, .Open_Parenthesis)

			n, _ := new(Ast_Node)
			n.expression = parse_expression(p) 

			parser_eat(p, .Close_Parenthesis)

			return n
	}
	fmt.printfln("Unexpected token %v, is not a valid unary expression", p.lookahead.kind)
	assert(false)
	return nil
}

token_precedence :: proc(p: ^Parser, kind: Token_Kind) -> int {
	#partial switch kind {
		case .Double_Equal, .Not_Equal, .Greater, .Greater_Equal, .Lesser, .Lesser_Equal:
			return 1
		case .Add, .Subtract:
			return 2
		case .Multiply, .Divide:
			return 3
	}
	return 0
}

parser_eat :: proc(p: ^Parser, kind: Token_Kind) -> Token{
	if p.lookahead.kind != kind {
		fmt.printfln("Unexpected token %v, expected %v", p.lookahead.kind, kind)
		assert(false)
	}else{
		//fmt.printfln("Eating token %v", kind)
		assert(kind != .EOF)
	}
	prev := p.lookahead
	advance_token(p)
	return prev
}

advance_token :: proc(p: ^Parser) -> bool{
	p.lookahead = scan(&p.tokenizer)
	if p.lookahead.kind == .EOF {
		return false
	}
	return true
}