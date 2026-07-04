using Microsoft.AspNetCore.Mvc;
using TodoApi.Models;
using TodoApi.Services;

namespace TodoApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class TodoController : ControllerBase
{
    private readonly ITodoService _service;

    public TodoController(ITodoService service) => _service = service;

    [HttpGet]
    public IActionResult GetAll() => Ok(_service.GetAll());

    [HttpGet("{id:int}")]
    public IActionResult GetById(int id)
    {
        var todo = _service.GetById(id);
        return todo is null ? NotFound() : Ok(todo);
    }

    [HttpPost]
    public IActionResult Create([FromBody] CreateTodoDto dto)
    {
        var todo = _service.Create(dto);
        return CreatedAtAction(nameof(GetById), new { id = todo.Id }, todo);
    }

    [HttpPut("{id:int}")]
    public IActionResult Update(int id, [FromBody] UpdateTodoDto dto)
    {
        var todo = _service.Update(id, dto);
        return todo is null ? NotFound() : Ok(todo);
    }

    [HttpDelete("{id:int}")]
    public IActionResult Delete(int id) =>
        _service.Delete(id) ? NoContent() : NotFound();
}
